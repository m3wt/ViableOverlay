// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import Foundation

// MARK: - LayoutKey

public struct LayoutKey {
    public let x: Double   // left edge in key units
    public let y: Double   // top edge in key units
    public let w: Double   // width in key units
    public let h: Double   // height in key units
    public let row: Int    // QMK matrix row
    public let col: Int    // QMK matrix column
}

// MARK: - KeyboardLayout

public struct KeyboardLayout {
    public let keys: [LayoutKey]
    public let matrixRows: Int
    public let matrixCols: Int

    public var width: Double  { keys.map { $0.x + $0.w }.max() ?? 1 }
    public var height: Double { keys.map { $0.y + $0.h }.max() ?? 1 }

    // MARK: - Factory

    public static func parse(from data: Data, fragmentSelections: [UInt8] = []) -> KeyboardLayout? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            dbg("[KeyboardLayout] JSON parse failed")
            return nil
        }

        let matrixRows = (json["matrix"] as? [String: Any])?["rows"] as? Int ?? 0
        let matrixCols = (json["matrix"] as? [String: Any])?["cols"] as? Int ?? 0

        var keys: [LayoutKey] = []

        // 1. Fragment-based layout (viable.json composition format)
        if let fragments = json["fragments"] as? [String: Any],
           let composition = json["composition"] as? [String: Any],
           let instances = composition["instances"] as? [[String: Any]] {
            keys = parseFragmentLayout(fragments: fragments, instances: instances,
                                       fragmentSelections: fragmentSelections)
        }

        // 2. Standard VIA layouts.keymap format
        if keys.isEmpty,
           let layouts = json["layouts"] as? [String: Any],
           let keymap = layouts["keymap"] as? [[Any]] {
            keys = parseVIAKeymap(keymap)
        }

        guard !keys.isEmpty else {
            dbg("[KeyboardLayout] No keys found in definition")
            return nil
        }

        dbg("[KeyboardLayout] Parsed \(keys.count) keys (\(matrixRows)×\(matrixCols) matrix)")
        return KeyboardLayout(keys: keys, matrixRows: matrixRows, matrixCols: matrixCols)
    }

    // MARK: - VIA keymap format

    /// Keys labeled "row,col" with standard KLE position encoding.
    private static func parseVIAKeymap(_ rows: [[Any]]) -> [LayoutKey] {
        var keys: [LayoutKey] = []
        var cx = 0.0, cy = 0.0
        var w = 1.0, h = 1.0
        var isDead = false

        for (rowIdx, row) in rows.enumerated() {
            if rowIdx > 0 { cy += 1; cx = 0 }
            w = 1; h = 1; isDead = false

            for item in row {
                if let props = item as? [String: Any] {
                    if let dx = (props["x"] as? NSNumber)?.doubleValue { cx += dx }
                    if let dy = (props["y"] as? NSNumber)?.doubleValue { cy += dy }
                    if let kw = (props["w"] as? NSNumber)?.doubleValue { w = kw }
                    if let kh = (props["h"] as? NSNumber)?.doubleValue { h = kh }
                    if props["d"] as? Bool == true { isDead = true }
                    if props["d"] as? Int == 1    { isDead = true }
                } else if let label = item as? String {
                    defer {
                        cx += w
                        w = 1; h = 1; isDead = false
                    }
                    guard !isDead else { continue }

                    // Label: "row,col" or "row,col\n..." or "row,col\n\n\nN,M"
                    let first = label.split(separator: "\n", omittingEmptySubsequences: false)
                        .first.map(String.init) ?? label
                    guard let (row, col) = parseMatrixPos(first) else { continue }
                    keys.append(LayoutKey(x: cx, y: cy, w: w, h: h, row: row, col: col))
                }
            }
        }
        return keys
    }

    private static func parseMatrixPos(_ s: String) -> (Int, Int)? {
        let parts = s.split(separator: ",")
        guard parts.count == 2,
              let r = Int(parts[0].trimmingCharacters(in: .whitespaces)),
              let c = Int(parts[1].trimmingCharacters(in: .whitespaces)) else { return nil }
        return (r, c)
    }

    // MARK: - Fragment layout format

    private static func parseFragmentLayout(
        fragments: [String: Any],
        instances: [[String: Any]],
        fragmentSelections: [UInt8]
    ) -> [LayoutKey] {
        var keys: [LayoutKey] = []

        for (instanceIdx, instance) in instances.enumerated() {
            var fragmentName: String?
            var matrixMap: [[Int]]?
            var placement: (Double, Double)?

            if let frag = instance["fragment"] as? String,
               let mm   = instance["matrix_map"] as? [[Int]],
               let pl   = parsePlacement(instance["placement"]) {
                fragmentName = frag
                matrixMap    = mm
                placement    = pl
            } else if let options = instance["fragment_options"] as? [[String: Any]] {
                // The firmware stores the option INDEX (0-based position in fragment_options),
                // not the fragment's numeric "id" field. 0xFF means no selection.
                let selectedIdx: Int? = instanceIdx < fragmentSelections.count
                    && fragmentSelections[instanceIdx] != 0xFF
                    ? Int(fragmentSelections[instanceIdx]) : nil

                let chosen: [String: Any]?
                if let idx = selectedIdx, idx < options.count {
                    chosen = options[idx]
                    dbg("[KeyboardLayout] Instance \(instanceIdx): option[\(idx)] → \(chosen?["fragment"] as? String ?? "?")")
                } else {
                    chosen = options.first(where: { $0["default"] as? Bool == true }) ?? options.first
                }
                fragmentName = chosen?["fragment"] as? String
                matrixMap    = chosen?["matrix_map"] as? [[Int]]
                placement    = chosen.flatMap { parsePlacement($0["placement"]) }
            }

            guard let fragName = fragmentName,
                  let mm       = matrixMap,
                  let pl       = placement,
                  let fragDef  = fragments[fragName] as? [String: Any],
                  let kle      = fragDef["kle"] as? [[Any]] else { continue }

            let fragPositions = parseFragmentKLE(kle)
            guard fragPositions.count == mm.count else {
                dbg("[KeyboardLayout] Fragment \(fragName): \(fragPositions.count) KLE keys vs \(mm.count) matrix entries")
                continue
            }

            for (i, pos) in fragPositions.enumerated() {
                let matPos = mm[i]
                guard matPos.count == 2 else { continue }
                keys.append(LayoutKey(
                    x: pos.x + pl.0,
                    y: pos.y + pl.1,
                    w: pos.w,
                    h: pos.h,
                    row: matPos[0],
                    col: matPos[1]
                ))
            }
        }
        return keys
    }

    private struct FragPos { let x, y, w, h: Double }

    private static func parseFragmentKLE(_ rows: [[Any]]) -> [FragPos] {
        var result: [FragPos] = []
        var cx = 0.0, cy = 0.0
        var w = 1.0, h = 1.0

        for (rowIdx, row) in rows.enumerated() {
            if rowIdx > 0 { cy += 1; cx = 0 }
            w = 1; h = 1

            for item in row {
                if let props = item as? [String: Any] {
                    if let dx = (props["x"] as? NSNumber)?.doubleValue { cx += dx }
                    if let dy = (props["y"] as? NSNumber)?.doubleValue { cy += dy }
                    if let kw = (props["w"] as? NSNumber)?.doubleValue { w = kw }
                    if let kh = (props["h"] as? NSNumber)?.doubleValue { h = kh }
                } else if item is String {
                    result.append(FragPos(x: cx, y: cy, w: w, h: h))
                    cx += w
                    w = 1; h = 1
                }
            }
        }
        return result
    }

    private static func parsePlacement(_ value: Any?) -> (Double, Double)? {
        guard let dict = value as? [String: Any] else { return nil }
        let x = (dict["x"] as? NSNumber)?.doubleValue ?? 0
        let y = (dict["y"] as? NSNumber)?.doubleValue ?? 0
        return (x, y)
    }
}
