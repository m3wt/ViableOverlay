// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import SwiftUI
import ViableOverlayCore

struct MenuBarPopoverView: View {
    @Bindable var state: AppState
    @State private var combo: HotKeyCombo?
    var onQuit: (() -> Void)?
    var onReload: (() -> Void)?
    var onHotKeyChanged: ((HotKeyCombo?) -> Void)?
    var onRecordingChanged: ((Bool) -> Void)?

    init(state: AppState, initialCombo: HotKeyCombo? = nil, onQuit: (() -> Void)? = nil, onReload: (() -> Void)? = nil, onHotKeyChanged: ((HotKeyCombo?) -> Void)? = nil, onRecordingChanged: ((Bool) -> Void)? = nil) {
        self.state = state
        self._combo = State(initialValue: initialCombo)
        self.onQuit = onQuit
        self.onReload = onReload
        self.onHotKeyChanged = onHotKeyChanged
        self.onRecordingChanged = onRecordingChanged
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Connection status
            HStack {
                Circle()
                    .fill(state.isConnected ? Color.green : Color.secondary)
                    .frame(width: 8, height: 8)
                Text(state.isConnected ? "Connected" : "No keyboard detected")
                    .foregroundStyle(state.isConnected ? .primary : .secondary)
                    .font(.subheadline)
            }

            // Layer indicator
            if state.isConnected {
                HStack {
                    Text(state.displayName)
                        .font(.system(.body, design: .monospaced))
                        .contentTransition(.numericText())
                        .animation(.spring(duration: 0.2), value: state.currentLayer)
                    Spacer()
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(.quaternary)
                )

                Button {
                    onReload?()
                } label: {
                    Label("Reload Keymap", systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .disabled(state.keymapLoadState == .loading)
            }

            Divider()

            // Controls
            HStack {
                Text("Show HUD Overlay")
                Spacer()
                Toggle("", isOn: $state.showHUD)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
            }

            HStack {
                Text("Toggle Hotkey")
                    .font(.subheadline)
                Spacer()
                HotKeyRecorderView(
                    combo: $combo,
                    onComboChanged: { newCombo in
                        onHotKeyChanged?(newCombo)
                    },
                    onRecordingChanged: onRecordingChanged
                )
                .frame(width: 120, height: 22)
            }

            if state.showHUD {
                Divider()

                LabeledSlider("HUD Size", value: $state.hudScale, in: 0.5...2.0, step: 0.1,
                              valueText: String(format: "%.1fx", state.hudScale))

                HStack {
                    Text("HUD Position")
                        .font(.subheadline)
                    Spacer()
                    HUDPositionPicker(state: state)
                }

                Divider()

                LabeledSlider("Background Opacity", value: $state.hudOpacity, in: 0.0...1.0,
                              valueText: String(format: "%.0f%%", state.hudOpacity * 100))

                LabeledSlider("Key Opacity", value: $state.keyOpacity, in: 0.0...1.0,
                              valueText: String(format: "%.0f%%", state.keyOpacity * 100))
            }

            Divider()

            Button(role: .destructive) {
                onQuit?()
            } label: {
                Label("Quit", systemImage: "power")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.red)
        }
        .padding(16)
        .frame(width: 260)
    }
}

private struct LabeledSlider: View {
    let label: String
    @Binding var value: CGFloat
    let range: ClosedRange<CGFloat>
    var step: CGFloat? = nil
    let valueText: String

    init(_ label: String, value: Binding<CGFloat>, in range: ClosedRange<CGFloat>,
         step: CGFloat? = nil, valueText: String) {
        self.label = label
        self._value = value
        self.range = range
        self.step = step
        self.valueText = valueText
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.subheadline)
                Spacer()
                Text(valueText)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            if let step {
                Slider(value: $value, in: range, step: step)
            } else {
                Slider(value: $value, in: range)
            }
        }
    }
}
