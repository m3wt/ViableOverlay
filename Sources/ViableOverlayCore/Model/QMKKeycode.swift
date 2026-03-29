// Copyright (c) 2026 Matt Westlake. All rights reserved.
// SPDX-License-Identifier: MIT

import Foundation

// MARK: - QMK Keycode decoder

public enum QMKKeycode {
    /// Returns a short display label for a 16-bit QMK keycode.
    public static func label(for kc: UInt16) -> String {
        switch kc {
        // Transparent / No-op
        case 0x0000: return ""
        case 0x0001: return "▽"

        // Letters A-Z  (KC_A=0x04 … KC_Z=0x1D)
        case 0x0004...0x001D:
            return String(UnicodeScalar(UInt32(kc - 0x0004) + UInt32(UInt8(ascii: "A")))!)

        // Digits 1-9, 0  (KC_1=0x1E … KC_0=0x27)
        case 0x001E...0x0026:
            return String(UInt8(kc - 0x001E + 1))
        case 0x0027: return "0"

        // Common keys
        case 0x0028: return "↵"   // Enter
        case 0x0029: return "ESC"
        case 0x002A: return "⌫"   // Backspace
        case 0x002B: return "⇥"   // Tab
        case 0x002C: return "SPC"
        case 0x002D: return "-"
        case 0x002E: return "="
        case 0x002F: return "["
        case 0x0030: return "]"
        case 0x0031: return "\\"
        case 0x0033: return ";"
        case 0x0034: return "'"
        case 0x0035: return "`"
        case 0x0036: return ","
        case 0x0037: return "."
        case 0x0038: return "/"
        case 0x0039: return "CAPS"

        // F-keys
        case 0x003A: return "F1"
        case 0x003B: return "F2"
        case 0x003C: return "F3"
        case 0x003D: return "F4"
        case 0x003E: return "F5"
        case 0x003F: return "F6"
        case 0x0040: return "F7"
        case 0x0041: return "F8"
        case 0x0042: return "F9"
        case 0x0043: return "F10"
        case 0x0044: return "F11"
        case 0x0045: return "F12"

        // Navigation / editing
        case 0x0046: return "PRSC"
        case 0x0047: return "SCRL"
        case 0x0048: return "PAUS"
        case 0x0049: return "INS"
        case 0x004A: return "HOME"
        case 0x004B: return "PGUP"
        case 0x004C: return "DEL"
        case 0x004D: return "END"
        case 0x004E: return "PGDN"
        case 0x004F: return "→"
        case 0x0050: return "←"
        case 0x0051: return "↓"
        case 0x0052: return "↑"

        // Numpad
        case 0x0053: return "NUM"
        case 0x0054: return "N/"
        case 0x0055: return "N*"
        case 0x0056: return "N-"
        case 0x0057: return "N+"
        case 0x0058: return "N↵"
        case 0x0059: return "N1"
        case 0x005A: return "N2"
        case 0x005B: return "N3"
        case 0x005C: return "N4"
        case 0x005D: return "N5"
        case 0x005E: return "N6"
        case 0x005F: return "N7"
        case 0x0060: return "N8"
        case 0x0061: return "N9"
        case 0x0062: return "N0"
        case 0x0063: return "N."
        case 0x0065: return "MENU"

        // F13-F24
        case 0x0068: return "F13"
        case 0x0069: return "F14"
        case 0x006A: return "F15"
        case 0x006B: return "F16"
        case 0x006C: return "F17"
        case 0x006D: return "F18"
        case 0x006E: return "F19"
        case 0x006F: return "F20"
        case 0x0070: return "F21"
        case 0x0071: return "F22"
        case 0x0072: return "F23"
        case 0x0073: return "F24"

        // Modifiers
        case 0x00E0: return "LCTL"
        case 0x00E1: return "LSFT"
        case 0x00E2: return "LALT"
        case 0x00E3: return "⌘"
        case 0x00E4: return "RCTL"
        case 0x00E5: return "RSFT"
        case 0x00E6: return "RALT"
        case 0x00E7: return "R⌘"

        // Mouse (0x00CD–0x00DF)
        case 0x00CD: return "M↑"
        case 0x00CE: return "M↓"
        case 0x00CF: return "M←"
        case 0x00D0: return "M→"
        case 0x00D1: return "M1"
        case 0x00D2: return "M2"
        case 0x00D3: return "M3"
        case 0x00D4: return "M4"
        case 0x00D5: return "M5"
        case 0x00D6: return "M6"
        case 0x00D7: return "M7"
        case 0x00D8: return "M8"
        case 0x00D9: return "WH↑"
        case 0x00DA: return "WH↓"
        case 0x00DB: return "WH←"
        case 0x00DC: return "WH→"
        case 0x00DD: return "ACL0"
        case 0x00DE: return "ACL1"
        case 0x00DF: return "ACL2"

        // Media / system (0x00A5 area)
        case 0x00A5: return "STOP"

        default: break
        }

        // QK_MODS: basic key + left modifiers (0x0100–0x1FFF)
        // Format: bits[12:8] = modifier mask, bits[7:0] = base keycode
        if kc >= 0x0100 && kc <= 0x1FFF {
            let mods = (kc >> 8) & 0x1F
            let base = kc & 0xFF
            // Shift-only on a symbol key → return the shifted symbol directly
            if mods == 0x02, let sym = shiftedSymbol[base] {
                return sym
            }
            let modStr = modsLabel(UInt8(mods))
            let baseStr = label(for: base)
            return modStr.isEmpty ? baseStr : "\(modStr)+\(baseStr)"
        }

        // QK_MOD_TAP: 0x2000–0x3FFF → MT(mod, kc)
        if kc >= 0x2000 && kc <= 0x3FFF {
            let mods = UInt8((kc >> 8) & 0x1F)
            let base = kc & 0xFF
            let baseStr = label(for: base)
            return "\(baseStr)\n/\(modsLabel(mods))"
        }

        // QK_LAYER_TAP: 0x4000–0x4FFF → LT(layer, kc)
        if kc >= 0x4000 && kc <= 0x4FFF {
            let layer = (kc >> 8) & 0x0F
            let base  = kc & 0xFF
            let baseStr = label(for: base)
            return "\(baseStr)\n/L\(layer)"
        }

        // QK_LAYER_MOD: 0x5000–0x51FF → LM(layer, mod)
        if kc >= 0x5000 && kc <= 0x51FF {
            let layer = (kc >> 4) & 0x0F
            return "LM(\(layer))"
        }

        // QK_TO: 0x5200–0x521F
        if kc >= 0x5200 && kc <= 0x521F {
            return "TO(\(kc & 0x1F))"
        }

        // QK_MOMENTARY: 0x5220–0x523F
        if kc >= 0x5220 && kc <= 0x523F {
            return "MO(\(kc & 0x1F))"
        }

        // QK_DEF_LAYER: 0x5240–0x525F
        if kc >= 0x5240 && kc <= 0x525F {
            return "DF(\(kc & 0x1F))"
        }

        // QK_TOGGLE_LAYER: 0x5260–0x527F
        if kc >= 0x5260 && kc <= 0x527F {
            return "TG(\(kc & 0x1F))"
        }

        // QK_ONE_SHOT_LAYER: 0x5280–0x529F
        if kc >= 0x5280 && kc <= 0x529F {
            return "OSL(\(kc & 0x1F))"
        }

        // QK_ONE_SHOT_MOD: 0x52A0–0x52BF
        if kc >= 0x52A0 && kc <= 0x52BF {
            return "OSM(\(modsLabel(UInt8(kc & 0x1F))))"
        }

        // QK_LAYER_TAP_TOGGLE (TT): 0x52C0–0x52DF
        if kc >= 0x52C0 && kc <= 0x52DF {
            return "TT(\(kc & 0x1F))"
        }

        // QK_TAP_DANCE: 0x5700–0x57FF
        if kc >= 0x5700 && kc <= 0x57FF {
            return "TD(\(kc & 0xFF))"
        }

        // Custom keycodes (QK_USER_0 = 0x7E40)
        if kc >= 0x7E40 && kc <= 0x7E54 {
            let labels: [UInt16: String] = [
                0x7E40: "L DPI+", 0x7E41: "L DPI-",
                0x7E42: "R DPI+", 0x7E43: "R DPI-",
                0x7E44: "L SCR",  0x7E45: "R SCR",
                0x7E46: "RECAL",  0x7E47: "MH TO",
                0x7E48: "CAPWRD", 0x7E49: "AX SCR",
                0x7E4A: "23/67",  0x7E4B: "45/67",
                0x7E4C: "2x",     0x7E4D: "3x",     0x7E4E: "5x",
                0x7E4F: "SCR\nHLD", 0x7E50: "SCR\nTGL",
                0x7E51: "STATUS", 0x7E52: "AUTO\nM",
                0x7E53: "TURBO",  0x7E54: "NAT\nSCR",
            ]
            if let label = labels[kc] { return label }
        }

        // Custom / user keycodes
        if kc >= 0x7E00 {
            return "U\(String(format: "%X", kc))"
        }

        // Fallback: hex code
        return String(format: "%04X", kc)
    }

    /// Returns the shifted display label for a basic keycode (US layout).
    /// Returns nil for keys that don't change visually when shifted (modifiers, nav, F-keys, etc.).
    public static func shiftedLabel(for kc: UInt16) -> String? {
        return shiftedSymbol[kc]
    }

    // MARK: - Shifted symbol lookup (US layout)

    /// Maps base keycodes to their shifted symbol for US keyboard layout.
    /// Letters (0x04–0x1D) are excluded — S+A already renders as "A".
    private static let shiftedSymbol: [UInt16: String] = [
        0x1E: "!", 0x1F: "@", 0x20: "#", 0x21: "$", 0x22: "%",
        0x23: "^", 0x24: "&", 0x25: "*", 0x26: "(", 0x27: ")",
        0x2D: "_", 0x2E: "+", 0x2F: "{", 0x30: "}", 0x31: "|",
        0x33: ":", 0x34: "\"", 0x35: "~", 0x36: "<", 0x37: ">", 0x38: "?"
    ]

    // MARK: - Modifier label

    /// Returns a compact modifier string (e.g. "C+S") for the given QMK modifier bitmask.
    public static func modsLabel(_ mods: UInt8) -> String {
        var parts: [String] = []
        if mods & 0x01 != 0 { parts.append("C") }
        if mods & 0x02 != 0 { parts.append("S") }
        if mods & 0x04 != 0 { parts.append("A") }
        if mods & 0x08 != 0 { parts.append("⌘") }
        if mods & 0x10 != 0 { parts.append("RC") }
        if mods & 0x20 != 0 { parts.append("RS") }
        if mods & 0x40 != 0 { parts.append("RA") }
        if mods & 0x80 != 0 { parts.append("R⌘") }
        return parts.joined(separator: "+")
    }
}
