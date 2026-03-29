// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import SwiftUI
import ViableOverlayCore

struct HUDPositionPicker: View {
    @Bindable var state: AppState

    private let cols = 3
    private let rows = 3
    private let dotSize: CGFloat = 6
    private let tapSize: CGFloat = 14
    private let gridWidth: CGFloat = 56
    private let gridHeight: CGFloat = 36

    // fx values for columns: left, center, right
    private let fxValues: [CGFloat] = [0.0, 0.5, 1.0]
    // fy values for rows (top-to-bottom in SwiftUI = top-to-bottom on screen)
    // SwiftUI row 0 = top of picker = fy 1.0 (top of screen)
    private let fyValues: [CGFloat] = [1.0, 0.5, 0.0]

    private var currentAnchor: HUDAnchor {
        state.hudAnchor ?? HUDAnchor(fx: 1.0, fy: 0.0)
    }

    private func isNearest(fx: CGFloat, fy: CGFloat) -> Bool {
        let anchor = currentAnchor
        let snapFx = fxValues.min(by: { abs($0 - anchor.fx) < abs($1 - anchor.fx) })!
        let snapFy = fyValues.min(by: { abs($0 - anchor.fy) < abs($1 - anchor.fy) })!
        return fx == snapFx && fy == snapFy
    }

    var body: some View {
        let colSpacing = (gridWidth - tapSize) / CGFloat(cols - 1)
        let rowSpacing = (gridHeight - tapSize) / CGFloat(rows - 1)

        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.secondary.opacity(0.4), lineWidth: 1)
                .frame(width: gridWidth, height: gridHeight)

            ForEach(0..<rows, id: \.self) { row in
                ForEach(0..<cols, id: \.self) { col in
                    let fx = fxValues[col]
                    let fy = fyValues[row]
                    let selected = isNearest(fx: fx, fy: fy)

                    Circle()
                        .fill(selected ? Color.accentColor : Color.secondary.opacity(0.5))
                        .frame(width: selected ? dotSize + 2 : dotSize,
                               height: selected ? dotSize + 2 : dotSize)
                        .frame(width: tapSize, height: tapSize)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            state.hudAnchor = HUDAnchor(fx: fx, fy: fy)
                        }
                        .offset(
                            x: CGFloat(col) * colSpacing - (gridWidth - tapSize) / 2,
                            y: CGFloat(row) * rowSpacing - (gridHeight - tapSize) / 2
                        )
                }
            }
        }
        .frame(width: gridWidth, height: gridHeight)
    }
}
