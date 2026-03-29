// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import AppKit
import SwiftUI
import ViableOverlayCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var hudWindow: NSPanel?

    let state: AppState
    private let hid: HIDManager
    private var client: ViableClient!
    private var pollTask: Task<Void, Never>?
    private let globalHotKey = GlobalHotKey()
    private(set) var hotKeyCombo: HotKeyCombo?
    private var isRepositioningHUD = false

    init(state: AppState) {
        self.state = state
        self.hid = HIDManager()
        self.hotKeyCombo = HotKeyConfig.load()
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        client = ViableClient(hid: hid)

        hid.onConnect = { [weak self] in
            guard let self else { return }
            dbg("[App] Keyboard connected — starting poll")
            self.startPolling()
        }

        hid.onDisconnect = { [weak self] in
            guard let self else { return }
            dbg("[App] Keyboard disconnected")
            self.stopPolling()
            self.state.isConnected = false
            self.state.layout      = nil
            self.state.keymapStore = nil
            self.state.keymapLoadState = .idle
            self.syncHUDVisibility()
        }

        setupStatusItem()
        setupPopover()
        setupHUDWindow()
        registerHotKey()

        hid.start()

        // Auto-save persisted state on change + sync HUD visibility/size
        Task { @MainActor [weak self] in
            guard let self else { return }
            var lastShowHUD = self.state.showHUD
            var lastHudOpacity = self.state.hudOpacity
            var lastKeyOpacity = self.state.keyOpacity
            var lastHudScale = self.state.hudScale
            var lastLayerNames = self.state.layerNames
            var lastHudAnchor = self.state.hudAnchor
            while true {
                try? await Task.sleep(nanoseconds: 250_000_000)
                if self.state.showHUD != lastShowHUD
                    || self.state.hudOpacity != lastHudOpacity
                    || self.state.keyOpacity != lastKeyOpacity
                    || self.state.hudScale != lastHudScale
                    || self.state.layerNames != lastLayerNames
                    || self.state.hudAnchor != lastHudAnchor {
                    if self.state.showHUD != lastShowHUD {
                        self.syncHUDVisibility()
                    }
                    if self.state.hudScale != lastHudScale {
                        if let layout = self.state.layout {
                            self.resizeHUDForLayout(layout)
                        }
                    }
                    if self.state.hudAnchor != lastHudAnchor {
                        self.applyHudAnchor()
                    }
                    lastShowHUD = self.state.showHUD
                    lastHudOpacity = self.state.hudOpacity
                    lastKeyOpacity = self.state.keyOpacity
                    lastHudScale = self.state.hudScale
                    lastLayerNames = self.state.layerNames
                    lastHudAnchor = self.state.hudAnchor
                    self.state.save()
                }
            }
        }
    }

    // MARK: - Polling

    private func startPolling() {
        stopPolling()
        pollTask = Task { @MainActor [weak self] in
            guard let self else { return }

            // Bootstrap with retry — device may not be ready immediately after plug-in
            while !Task.isCancelled {
                do {
                    try await self.client.bootstrap()
                    break
                } catch {
                    dbg("[App] Bootstrap failed: \(error), retrying in 1s...")
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
            }
            guard !Task.isCancelled else { return }

            self.state.isConnected = true
            self.syncHUDVisibility()

            // Load keymap definition + full keymap (once, sequentially)
            await self.loadKeymapData()

            // Poll loop at ~100ms
            while !Task.isCancelled {
                do {
                    let layer = try await self.client.layerStateGet()
                    if self.state.currentLayer != layer {
                        dbg("[App] Layer → \(layer)")
                        self.state.currentLayer = layer
                    }

                    if let layout = self.state.layout {
                        let matrix = try await self.client.viaGetMatrixState(rows: layout.matrixRows)
                        if matrix != self.state.pressedMatrix {
                            self.state.pressedMatrix = matrix
                        }
                    }
                } catch ViableError.deviceError {
                    dbg("[App] deviceError — re-bootstrapping")
                    do { try await self.client.bootstrap() } catch {}
                } catch ViableError.timeout {
                    // Transient — no action needed
                } catch {
                    dbg("[App] Poll error: \(error)")
                }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
    }

    private func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    // MARK: - Keymap loading

    private func reloadKeymap() {
        guard state.isConnected, client != nil else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.loadKeymapData()
        }
    }

    @MainActor private func loadKeymapData() async {
        state.keymapLoadState = .loading

        do {
            // Layer count first (needed for sizing the keymap buffer)
            let layerCount = try await client.viaGetLayerCount()
            state.layerCount = layerCount
            dbg("[App] VIA layer count: \(layerCount)")

            // Fragment selections: EEPROM (0x19) preferred, hardware detection (0x18) as fallback.
            // Errors are non-fatal — we fall back to JSON default/first logic.
            let eepromSel    = (try? await client.getFragmentSelections()) ?? []
            let hardwareDet  = (try? await client.getFragmentHardware())   ?? []
            let selCount     = max(eepromSel.count, hardwareDet.count)
            var fragmentSel  = [UInt8](repeating: 0xFF, count: selCount)
            for i in 0..<selCount {
                let e = i < eepromSel.count   ? eepromSel[i]   : 0xFF
                let h = i < hardwareDet.count ? hardwareDet[i] : 0xFF
                fragmentSel[i] = e != 0xFF ? e : h
            }
            dbg("[App] Fragment selections: [\(fragmentSel.map { $0 == 0xFF ? "?" : "\($0)" }.joined(separator: ","))]")

            // Keyboard definition (LZMA → JSON → layout)
            let jsonData = try await client.downloadDefinition()
            guard let layout = KeyboardLayout.parse(from: jsonData, fragmentSelections: fragmentSel) else {
                throw ViableError.invalidResponse
            }
            state.layout = layout
            dbg("[App] Layout: \(layout.keys.count) keys, \(layout.width)u × \(layout.height)u")

            // Full keymap buffer
            let totalBytes = layerCount * layout.matrixRows * layout.matrixCols * 2
            var buf = Data(capacity: totalBytes)
            var offset = 0
            while offset < totalBytes {
                let chunk = try await client.viaGetKeymapBuffer(offset: UInt16(offset))
                guard !chunk.isEmpty else { break }
                buf.append(chunk)
                offset += chunk.count
            }
            state.keymapStore = KeymapStore(
                layerCount: layerCount,
                rows: layout.matrixRows,
                cols: layout.matrixCols,
                rawBuffer: buf
            )
            state.keymapLoadState = .loaded
            dbg("[App] Keymap loaded (\(buf.count) bytes, \(layerCount) layers)")

            // Resize the HUD panel to fit the layout
            resizeHUDForLayout(layout)
            syncHUDVisibility()
        } catch {
            dbg("[App] Keymap load failed: \(error)")
            state.keymapLoadState = .failed(error.localizedDescription)
        }
    }

    // MARK: - Status Item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        guard let button = statusItem.button else { return }
        if let image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "Viable Overlay") {
            image.isTemplate = true
            button.image = image
        }
        button.action = #selector(statusItemClicked)
        button.target = self
    }

    @objc private func statusItemClicked() {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            guard let button = statusItem.button else { return }
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            // NSPopover mis-positions itself against NSStatusBarButton; align manually.
            if let popoverWindow = popover.contentViewController?.view.window,
               let buttonWindow = button.window {
                let x = popoverWindow.frame.origin.x
                let y = buttonWindow.frame.minY - popoverWindow.frame.height
                popoverWindow.setFrameOrigin(NSPoint(x: x, y: y))
            }
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    // MARK: - Global Hotkey

    private func registerHotKey() {
        if let combo = hotKeyCombo {
            globalHotKey.register(combo: combo) { [weak self] in
                guard let self else { return }
                self.state.showHUD.toggle()
            }
            dbg("[App] Registered hotkey: \(combo.displayLabel)")
        } else {
            globalHotKey.unregister()
            dbg("[App] Hotkey disabled")
        }
    }

    func updateHotKey(combo: HotKeyCombo?) {
        hotKeyCombo = combo
        HotKeyConfig.save(combo)
        registerHotKey()
    }

    // MARK: - Popover

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView(
                state: state,
                initialCombo: hotKeyCombo,
                onQuit: { NSApp.terminate(nil) },
                onReload: { [weak self] in self?.reloadKeymap() },
                onHotKeyChanged: { [weak self] combo in self?.updateHotKey(combo: combo) },
                onRecordingChanged: { [weak self] recording in
                    guard let self else { return }
                    if recording {
                        self.globalHotKey.unregister()
                    } else {
                        self.registerHotKey()
                    }
                }
            )
        )
    }

    // MARK: - HUD Window

    private func setHUDFrame(_ frame: NSRect, display: Bool = false) {
        guard let panel = hudWindow else { return }
        isRepositioningHUD = true
        panel.setFrame(frame, display: display)
        isRepositioningHUD = false
    }

    private func setupHUDWindow() {
        let panel = makeHUDPanel()
        let defaultSize = NSSize(width: 400, height: 120)
        isRepositioningHUD = true
        panel.setFrame(hudRect(size: defaultSize), display: false)
        isRepositioningHUD = false

        let hostView = NSHostingView(
            rootView: KeymapView(state: state) { [weak self] in
                self?.state.showHUD = false
            }
        )
        hostView.autoresizingMask = [.width, .height]
        panel.contentView = hostView
        hudWindow = panel

        NotificationCenter.default.addObserver(
            self, selector: #selector(hudWindowDidMove),
            name: NSWindow.didMoveNotification, object: panel
        )

    }

    private func makeHUDPanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        return panel
    }

    @MainActor private func applyHudAnchor() {
        guard let panel = hudWindow else { return }
        setHUDFrame(hudRect(size: panel.frame.size), display: panel.isVisible)
    }

    @objc private func hudWindowDidMove(_ notification: Notification) {
        guard !isRepositioningHUD,
              let panel = hudWindow,
              let screen = panel.screen ?? NSScreen.screens.first else { return }
        let vf = screen.visibleFrame
        let frame = panel.frame
        let spanX = vf.width - frame.width
        let spanY = vf.height - frame.height
        let fx = spanX > 0 ? (frame.origin.x - vf.minX) / spanX : 0.5
        let fy = spanY > 0 ? (frame.origin.y - vf.minY) / spanY : 0.5
        state.hudAnchor = HUDAnchor(fx: fx, fy: fy)
    }

    @MainActor private func resizeHUDForLayout(_ layout: KeyboardLayout) {
        guard let panel = hudWindow else { return }

        let keyUnit: CGFloat = min(54, min(870 / CGFloat(layout.width), 280 / CGFloat(layout.height))) * state.hudScale
        let canvasW  = CGFloat(layout.width)  * keyUnit
        let canvasH  = CGFloat(layout.height) * keyUnit
        let headerH: CGFloat = 48   // header + top padding
        let padding:  CGFloat = 24  // horizontal + bottom padding

        let newSize = NSSize(
            width:  canvasW + padding,
            height: canvasH + headerH + padding * 0.5
        )

        setHUDFrame(hudRect(size: newSize), display: panel.isVisible)
    }

    private func hudRect(size: NSSize) -> NSRect {
        if let anchor = state.hudAnchor {
            let screen = NSScreen.screens.first ?? NSScreen.main
            guard let vf = screen?.visibleFrame else {
                return NSRect(x: 100, y: 100, width: size.width, height: size.height)
            }
            let fx = anchor.fx
            let fy = anchor.fy
            let x = vf.minX + fx * max(vf.width - size.width, 0)
            let y = vf.minY + fy * max(vf.height - size.height, 0)
            return NSRect(origin: NSPoint(x: x, y: y), size: size)
        }
        return bottomRightRect(size: size)
    }

    private func bottomRightRect(size: NSSize) -> NSRect {
        guard let screen = NSScreen.main else {
            return NSRect(x: 100, y: 100, width: size.width, height: size.height)
        }
        let margin: CGFloat = 24
        let x = screen.visibleFrame.maxX - size.width  - margin
        let y = screen.visibleFrame.minY + margin
        return NSRect(origin: NSPoint(x: x, y: y), size: size)
    }

    func syncHUDVisibility() {
        guard let panel = hudWindow else { return }
        if state.showHUD && state.isConnected && state.layout != nil {
            if !panel.isVisible { panel.orderFront(nil) }
        } else {
            if panel.isVisible  { panel.orderOut(nil) }
        }
    }
}
