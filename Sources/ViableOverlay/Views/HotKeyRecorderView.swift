// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import SwiftUI
import AppKit
import Carbon

struct HotKeyRecorderView: NSViewRepresentable {
    @Binding var combo: HotKeyCombo?
    var onComboChanged: ((HotKeyCombo?) -> Void)?
    var onRecordingChanged: ((Bool) -> Void)?

    func makeNSView(context: Context) -> HotKeyRecorderNSView {
        let view = HotKeyRecorderNSView()
        view.combo = combo
        view.onComboChanged = { newCombo in
            combo = newCombo
            onComboChanged?(newCombo)
        }
        view.onRecordingChanged = onRecordingChanged
        return view
    }

    func updateNSView(_ nsView: HotKeyRecorderNSView, context: Context) {
        nsView.combo = combo
        nsView.needsDisplay = true
    }
}

final class HotKeyRecorderNSView: NSView {
    var combo: HotKeyCombo?
    var onComboChanged: ((HotKeyCombo?) -> Void)?
    var onRecordingChanged: ((Bool) -> Void)?

    private var isRecording = false {
        didSet {
            needsDisplay = true
            onRecordingChanged?(isRecording)
        }
    }

    override var acceptsFirstResponder: Bool { true }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 120, height: 22)
    }

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5)

        if isRecording {
            NSColor.controlAccentColor.withAlphaComponent(0.15).setFill()
            path.fill()
            NSColor.controlAccentColor.setStroke()
        } else {
            NSColor.controlBackgroundColor.setFill()
            path.fill()
            NSColor.separatorColor.setStroke()
        }
        path.lineWidth = 1
        path.stroke()

        let text: String
        let color: NSColor
        if isRecording {
            text = "Type shortcut..."
            color = .controlAccentColor
        } else if let combo {
            text = combo.displayLabel
            color = .labelColor
        } else {
            text = "Record Shortcut"
            color = .secondaryLabelColor
        }

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: color,
        ]
        let str = NSAttributedString(string: text, attributes: attrs)
        let strSize = str.size()
        let strRect = NSRect(
            x: (bounds.width - strSize.width) / 2,
            y: (bounds.height - strSize.height) / 2,
            width: strSize.width,
            height: strSize.height
        )
        str.draw(in: strRect)
    }

    override func mouseDown(with event: NSEvent) {
        if isRecording {
            // Clicking while recording cancels
            isRecording = false
            window?.makeFirstResponder(nil)
        } else {
            window?.makeFirstResponder(self)
            isRecording = true
        }
    }

    override func keyDown(with event: NSEvent) {
        guard isRecording else {
            super.keyDown(with: event)
            return
        }
        // Handle non-modifier keys (Escape, Delete) that don't go through performKeyEquivalent
        handleRecordingKey(with: event)
    }

    override func resignFirstResponder() -> Bool {
        if isRecording {
            isRecording = false
        }
        return super.resignFirstResponder()
    }

    // Modifier+key combos arrive here first; handle recording and suppress system beep
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard isRecording else { return super.performKeyEquivalent(with: event) }
        handleRecordingKey(with: event)
        return true
    }

    private func handleRecordingKey(with event: NSEvent) {
        let keyCode = event.keyCode

        // Escape: cancel recording
        if keyCode == UInt16(kVK_Escape) {
            isRecording = false
            window?.makeFirstResponder(nil)
            return
        }

        // Delete/Backspace: clear the hotkey
        if keyCode == UInt16(kVK_Delete) || keyCode == UInt16(kVK_ForwardDelete) {
            combo = nil
            onComboChanged?(nil)
            isRecording = false
            window?.makeFirstResponder(nil)
            return
        }

        // Require at least one modifier
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let hasModifier = mods.contains(.command) || mods.contains(.option) ||
                          mods.contains(.control) || mods.contains(.shift)
        guard hasModifier else { return }

        let carbonMods = HotKeyCombo.carbonModifiers(from: mods)
        let newCombo = HotKeyCombo(keyCode: UInt32(keyCode), modifiers: carbonMods)
        combo = newCombo
        onComboChanged?(newCombo)
        isRecording = false
        window?.makeFirstResponder(nil)
    }
}
