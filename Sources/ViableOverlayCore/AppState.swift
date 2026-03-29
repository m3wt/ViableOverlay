// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import Foundation
import Observation

public enum KeymapLoadState: Equatable {
    case idle, loading, loaded, failed(String)
}

public struct HUDAnchor: Equatable {
    public var fx: CGFloat  // 0.0 = left edge, 1.0 = right edge
    public var fy: CGFloat  // 0.0 = bottom edge, 1.0 = top edge

    public init(fx: CGFloat, fy: CGFloat) {
        self.fx = min(max(fx, 0), 1)
        self.fy = min(max(fy, 0), 1)
    }
}

@Observable
public final class AppState {
    public var currentLayer: Int = 0
    public var isConnected: Bool = false
    public var showHUD: Bool = false
    public var hudOpacity: CGFloat = 0.0
    public var keyOpacity: CGFloat = 1.0
    public var hudScale: CGFloat = 1.0
    public var layerNames: [Int: String] = [:]
    public var hudAnchor: HUDAnchor? = nil

    // Keymap / layout (populated after keyboard connect)
    public var layout: KeyboardLayout? = nil
    public var keymapStore: KeymapStore? = nil
    public var layerCount: Int = 0
    public var keymapLoadState: KeymapLoadState = .idle
    public var pressedMatrix: [UInt8] = []

    public var displayName: String {
        layerNames[currentLayer].map { "Layer \(currentLayer) · \($0)" }
            ?? "Layer \(currentLayer)"
    }

    public init() {
        load()
    }

    // MARK: - Persistence

    public func load() {
        let d = UserDefaults.standard
        func ifSet<T>(_ key: String, _ read: (String) -> T, apply: (T) -> Void) {
            if d.object(forKey: key) != nil { apply(read(key)) }
        }
        ifSet("showHUD", d.bool)       { showHUD = $0 }
        ifSet("hudOpacity", d.double)   { hudOpacity = $0 }
        ifSet("keyOpacity", d.double)   { keyOpacity = $0 }
        ifSet("hudScale", d.double)     { hudScale = $0 }
        if let dict = d.dictionary(forKey: "layerNames") as? [String: String] {
            layerNames = dict.reduce(into: [:]) { result, pair in
                if let key = Int(pair.key) { result[key] = pair.value }
            }
        }
        if let dict = d.dictionary(forKey: "hudAnchor"),
           let fx = dict["fx"] as? Double,
           let fy = dict["fy"] as? Double {
            hudAnchor = HUDAnchor(fx: fx, fy: fy)
        }
    }

    public func save() {
        let d = UserDefaults.standard
        d.set(showHUD, forKey: "showHUD")
        d.set(hudOpacity, forKey: "hudOpacity")
        d.set(keyOpacity, forKey: "keyOpacity")
        d.set(hudScale, forKey: "hudScale")
        let stringKeys = layerNames.reduce(into: [String: String]()) { result, pair in
            result[String(pair.key)] = pair.value
        }
        d.set(stringKeys, forKey: "layerNames")
        if let anchor = hudAnchor {
            d.set(["fx": anchor.fx, "fy": anchor.fy], forKey: "hudAnchor")
        } else {
            d.removeObject(forKey: "hudAnchor")
        }
    }
}
