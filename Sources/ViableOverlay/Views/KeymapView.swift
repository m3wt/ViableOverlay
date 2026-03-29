// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import SwiftUI
import ViableOverlayCore

struct KeymapView: View {
    @Bindable var state: AppState
    var onDismiss: (() -> Void)?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.4 * state.hudOpacity), radius: 12, y: 6)
                .opacity(state.hudOpacity)

            VStack(spacing: 0) {
                // Header: layer indicator
                header
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 8)

                // Body: keyboard canvas or loading state
                if let layout = state.layout, let store = state.keymapStore {
                    KeyCanvas(
                        layout: layout,
                        keymapStore: store,
                        activeLayer: state.currentLayer,
                        pressedMatrix: state.pressedMatrix,
                        hudScale: state.hudScale,
                        keyTransparency: 1.0 - state.keyOpacity
                    )
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                } else {
                    loadingBody
                        .frame(height: 80)
                        .padding(.bottom, 12)
                }
            }
        }
        .fixedSize()
        .onTapGesture { onDismiss?() }
        .help("Click to dismiss")
    }

    // MARK: - Sub-views

    private var header: some View {
        HStack(spacing: 8) {
            // Layer number badge
            Text("L")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
            Text("\(state.currentLayer)")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
                .foregroundStyle(.primary)
                .animation(.spring(duration: 0.2), value: state.currentLayer)

            if let name = state.layerNames[state.currentLayer] {
                Divider().frame(height: 18)
                Text(name.uppercased())
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if case .loading = state.keymapLoadState {
                ProgressView().scaleEffect(0.6)
            }
        }
    }

    @ViewBuilder
    private var loadingBody: some View {
        switch state.keymapLoadState {
        case .idle, .loaded:
            EmptyView()
        case .loading:
            HStack(spacing: 8) {
                ProgressView()
                Text("Loading keymap…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .failed(let msg):
            Text("Keymap unavailable: \(msg)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
        }
    }
}

// MARK: - KeyCanvas

private struct KeyStyle {
    let fillWhite: CGFloat, fillFade: CGFloat
    let borderWhite: CGFloat, borderFade: CGFloat

    static let pressed     = KeyStyle(fillWhite: 0.55, fillFade: 0.55, borderWhite: 0.75, borderFade: 0.30)
    static let transparent = KeyStyle(fillWhite: 0.12, fillFade: 0.95, borderWhite: 0.18, borderFade: 0.88)
    static let normal      = KeyStyle(fillWhite: 0.22, fillFade: 0.86, borderWhite: 0.38, borderFade: 0.72)

    func fill(t: CGFloat) -> Color { Color(white: fillWhite).opacity(1.0 - fillFade * t) }
    func border(t: CGFloat) -> Color { Color(white: borderWhite).opacity(1.0 - borderFade * t) }
}

/// Canvas that renders all keys for a given layer.
private struct KeyCanvas: View {
    let layout: KeyboardLayout
    let keymapStore: KeymapStore
    let activeLayer: Int
    let pressedMatrix: [UInt8]
    let hudScale: CGFloat
    let keyTransparency: CGFloat

    // Compute a key unit that fits the layout in a reasonable panel
    private var keyUnit: CGFloat {
        let maxWidth:  CGFloat = 870
        let maxHeight: CGFloat = 280
        let byWidth  = maxWidth  / CGFloat(layout.width)
        let byHeight = maxHeight / CGFloat(layout.height)
        return min(byWidth, byHeight, 54) * hudScale
    }

    private var canvasWidth:  CGFloat { CGFloat(layout.width)  * keyUnit }
    private var canvasHeight: CGFloat { CGFloat(layout.height) * keyUnit }

    /// Resolve a keycode through transparent layers, matching QMK fallthrough.
    private func effectiveKeycode(row: Int, col: Int) -> UInt16 {
        for layer in stride(from: activeLayer, through: 0, by: -1) {
            let kc = keymapStore.keycode(layer: layer, row: row, col: col)
            if kc != 0x0001 { return kc }  // not KC_TRANSPARENT
        }
        return 0x0000  // KC_NO
    }

    /// Whether any physical shift key is currently pressed.
    private var isShiftPressed: Bool {
        for key in layout.keys {
            if key.row < pressedMatrix.count,
               pressedMatrix[key.row] & (1 << key.col) != 0 {
                let kc = effectiveKeycode(row: key.row, col: key.col)
                // LSFT, RSFT, or OSM(Shift) = 0x52A2
                if kc == 0x00E1 || kc == 0x00E5 || kc == 0x52A2 {
                    return true
                }
            }
        }
        return false
    }

    var body: some View {
        Canvas { context, _ in
            let shiftActive = isShiftPressed
            for key in layout.keys {
                let kc    = keymapStore.keycode(layer: activeLayer, row: key.row, col: key.col)
                let label: String
                if shiftActive, let shifted = QMKKeycode.shiftedLabel(for: kc) {
                    label = shifted
                } else {
                    label = QMKKeycode.label(for: kc)
                }
                let isTransp = kc <= 0x0001
                let isPressed = key.row < pressedMatrix.count
                    && (pressedMatrix[key.row] & (1 << key.col)) != 0
                let gap: CGFloat = 2

                let rect = CGRect(
                    x:      CGFloat(key.x) * keyUnit + gap,
                    y:      CGFloat(key.y) * keyUnit + gap,
                    width:  CGFloat(key.w) * keyUnit - gap * 2,
                    height: CGFloat(key.h) * keyUnit - gap * 2
                )

                let t = keyTransparency
                let style: KeyStyle = isPressed ? .pressed : isTransp ? .transparent : .normal
                let path = Path(roundedRect: rect, cornerRadius: 5)
                context.fill(path, with: .color(style.fill(t: t)))
                context.stroke(path, with: .color(style.border(t: t)),
                               lineWidth: isPressed ? 1.5 : 0.75)

                guard !label.isEmpty && !isTransp else { continue }

                // Split label into two lines if "/"  separator present
                let lines = label.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
                let fontSize = max(7, min(keyUnit * 0.27, 11))

                if lines.count == 1 {
                    context.draw(
                        Text(lines[0])
                            .font(.system(size: fontSize, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white),
                        at: CGPoint(x: rect.midX, y: rect.midY)
                    )
                } else {
                    // Two-line label (e.g., tap / hold)
                    let lineH = fontSize + 1
                    context.draw(
                        Text(lines[0])
                            .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white),
                        at: CGPoint(x: rect.midX, y: rect.midY - lineH * 0.5)
                    )
                    context.draw(
                        Text(lines[1])
                            .font(.system(size: max(6, fontSize - 1.5), weight: .regular, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.6)),
                        at: CGPoint(x: rect.midX, y: rect.midY + lineH * 0.5)
                    )
                }
            }
        }
        .frame(width: canvasWidth, height: canvasHeight)
        .animation(.spring(duration: 0.25), value: activeLayer)
        .animation(.easeOut(duration: 0.05), value: pressedMatrix)
    }
}
