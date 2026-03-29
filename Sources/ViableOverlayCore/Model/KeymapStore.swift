// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import Foundation

/// Holds all layer keymaps downloaded from the keyboard via VIA.
public struct KeymapStore {
    public let layerCount: Int
    public let matrixRows: Int
    public let matrixCols: Int

    // Flat storage: layers[layerIndex][row * cols + col]
    private let layers: [[UInt16]]

    public init(layerCount: Int, rows: Int, cols: Int, rawBuffer: Data) {
        self.layerCount  = layerCount
        self.matrixRows  = rows
        self.matrixCols  = cols

        let keysPerLayer  = rows * cols
        let bytesPerLayer = keysPerLayer * 2

        var parsed: [[UInt16]] = []
        for layer in 0..<layerCount {
            var keycodes = [UInt16](repeating: 0, count: keysPerLayer)
            for key in 0..<keysPerLayer {
                let off = layer * bytesPerLayer + key * 2
                if off + 1 < rawBuffer.count {
                    // QMK stores keycodes big-endian in EEPROM
                    keycodes[key] = (UInt16(rawBuffer[off]) << 8) | UInt16(rawBuffer[off + 1])
                }
            }
            parsed.append(keycodes)
        }
        self.layers = parsed
    }

    public func keycode(layer: Int, row: Int, col: Int) -> UInt16 {
        guard layer >= 0, layer < layerCount,
              row   >= 0, row   < matrixRows,
              col   >= 0, col   < matrixCols else { return 0 }
        return layers[layer][row * matrixCols + col]
    }
}
