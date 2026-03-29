import XCTest
@testable import ViableOverlayCore

final class QMKKeycodeTests: XCTestCase {

    // MARK: - Basic keycodes

    func testKCNO() {
        XCTAssertEqual(QMKKeycode.label(for: 0x0000), "")
    }

    func testKCTransparent() {
        XCTAssertEqual(QMKKeycode.label(for: 0x0001), "▽")
    }

    func testLetters() {
        XCTAssertEqual(QMKKeycode.label(for: 0x0004), "A")  // KC_A
        XCTAssertEqual(QMKKeycode.label(for: 0x001D), "Z")  // KC_Z
        XCTAssertEqual(QMKKeycode.label(for: 0x000B), "H")  // KC_H = 0x04 + 7
    }

    func testDigits() {
        XCTAssertEqual(QMKKeycode.label(for: 0x001E), "1")  // KC_1
        XCTAssertEqual(QMKKeycode.label(for: 0x0026), "9")  // KC_9
        XCTAssertEqual(QMKKeycode.label(for: 0x0027), "0")  // KC_0
    }

    func testCommonKeys() {
        XCTAssertEqual(QMKKeycode.label(for: 0x0028), "↵")    // Enter
        XCTAssertEqual(QMKKeycode.label(for: 0x0029), "ESC")
        XCTAssertEqual(QMKKeycode.label(for: 0x002A), "⌫")    // Backspace
        XCTAssertEqual(QMKKeycode.label(for: 0x002B), "⇥")    // Tab
        XCTAssertEqual(QMKKeycode.label(for: 0x002C), "SPC")
    }

    func testFKeys() {
        XCTAssertEqual(QMKKeycode.label(for: 0x003A), "F1")
        XCTAssertEqual(QMKKeycode.label(for: 0x0044), "F11")
        XCTAssertEqual(QMKKeycode.label(for: 0x0045), "F12")
        XCTAssertEqual(QMKKeycode.label(for: 0x0068), "F13")
        XCTAssertEqual(QMKKeycode.label(for: 0x0073), "F24")
    }

    func testModifiers() {
        XCTAssertEqual(QMKKeycode.label(for: 0x00E0), "LCTL")
        XCTAssertEqual(QMKKeycode.label(for: 0x00E1), "LSFT")
        XCTAssertEqual(QMKKeycode.label(for: 0x00E2), "LALT")
        XCTAssertEqual(QMKKeycode.label(for: 0x00E3), "⌘")
        XCTAssertEqual(QMKKeycode.label(for: 0x00E6), "RALT")
        XCTAssertEqual(QMKKeycode.label(for: 0x00E7), "R⌘")
    }

    // MARK: - QK_MODS (0x0100–0x1FFF)

    func testModPlusKey() {
        // LCTL + A = 0x0104 (mod bits[12:8]=0x01, base=0x04)
        XCTAssertEqual(QMKKeycode.label(for: 0x0104), "C+A")
        // LSFT + A = 0x0204 — letters stay as "S+A" (uppercase already implied)
        XCTAssertEqual(QMKKeycode.label(for: 0x0204), "S+A")
        // LCTL+LSFT + A = 0x0304
        XCTAssertEqual(QMKKeycode.label(for: 0x0304), "C+S+A")
        // LGUI + Z = 0x0801 + 0x1D = 0x081D
        XCTAssertEqual(QMKKeycode.label(for: 0x081D), "⌘+Z")
    }

    func testShiftedSymbols() {
        // Shift + digit/punctuation keys → display the shifted symbol directly
        XCTAssertEqual(QMKKeycode.label(for: 0x021E), "!")   // S+1
        XCTAssertEqual(QMKKeycode.label(for: 0x021F), "@")   // S+2
        XCTAssertEqual(QMKKeycode.label(for: 0x0220), "#")   // S+3
        XCTAssertEqual(QMKKeycode.label(for: 0x0221), "$")   // S+4
        XCTAssertEqual(QMKKeycode.label(for: 0x0222), "%")   // S+5
        XCTAssertEqual(QMKKeycode.label(for: 0x0223), "^")   // S+6
        XCTAssertEqual(QMKKeycode.label(for: 0x0224), "&")   // S+7
        XCTAssertEqual(QMKKeycode.label(for: 0x0225), "*")   // S+8
        XCTAssertEqual(QMKKeycode.label(for: 0x0226), "(")   // S+9
        XCTAssertEqual(QMKKeycode.label(for: 0x0227), ")")   // S+0
        XCTAssertEqual(QMKKeycode.label(for: 0x022D), "_")   // S+-
        XCTAssertEqual(QMKKeycode.label(for: 0x022E), "+")   // S+=
        XCTAssertEqual(QMKKeycode.label(for: 0x0235), "~")   // S+`
        XCTAssertEqual(QMKKeycode.label(for: 0x0238), "?")   // S+/
        // Multi-modifier combos are unchanged
        XCTAssertEqual(QMKKeycode.label(for: 0x031E), "C+S+1")  // C+S+1
    }

    func testModPlusKeyRecursion() {
        // A mod-combo on a non-letter base that itself returns a multi-char label
        // LCTL + SPC (0x002C) = 0x012C
        XCTAssertEqual(QMKKeycode.label(for: 0x012C), "C+SPC")
    }

    // MARK: - QK_MOD_TAP (0x2000–0x3FFF)

    func testModTap() {
        // MT(LCTL, A): 0x2104 → "A\n/C"
        XCTAssertEqual(QMKKeycode.label(for: 0x2104), "A\n/C")
        // MT(LSFT, SPC): 0x222C → "SPC\n/S"
        XCTAssertEqual(QMKKeycode.label(for: 0x222C), "SPC\n/S")
    }

    // MARK: - QK_LAYER_TAP (0x4000–0x4FFF)

    func testLayerTap() {
        // LT(1, SPC): 0x412C → "SPC\n/L1"
        XCTAssertEqual(QMKKeycode.label(for: 0x412C), "SPC\n/L1")
        // LT(3, ESC): 0x4329 → "ESC\n/L3"
        XCTAssertEqual(QMKKeycode.label(for: 0x4329), "ESC\n/L3")
    }

    // MARK: - Layer keycodes

    func testLayerKeycodes() {
        // TO(0): 0x5200
        XCTAssertEqual(QMKKeycode.label(for: 0x5200), "TO(0)")
        XCTAssertEqual(QMKKeycode.label(for: 0x5201), "TO(1)")
        // MO(3): 0x5223
        XCTAssertEqual(QMKKeycode.label(for: 0x5223), "MO(3)")
        // TG(2): 0x5262
        XCTAssertEqual(QMKKeycode.label(for: 0x5262), "TG(2)")
        // OSL(1): 0x5281
        XCTAssertEqual(QMKKeycode.label(for: 0x5281), "OSL(1)")
        // TT(4): 0x52C4
        XCTAssertEqual(QMKKeycode.label(for: 0x52C4), "TT(4)")
    }

    // MARK: - Tap Dance

    func testTapDance() {
        XCTAssertEqual(QMKKeycode.label(for: 0x5700), "TD(0)")
        XCTAssertEqual(QMKKeycode.label(for: 0x5705), "TD(5)")
        XCTAssertEqual(QMKKeycode.label(for: 0x57FF), "TD(255)")
    }

    // MARK: - Mouse keycodes (0x00CD–0x00DF)

    func testMouseKeycodes() {
        XCTAssertEqual(QMKKeycode.label(for: 0x00CD), "M↑")   // MS_UP
        XCTAssertEqual(QMKKeycode.label(for: 0x00CE), "M↓")   // MS_DOWN
        XCTAssertEqual(QMKKeycode.label(for: 0x00CF), "M←")   // MS_LEFT
        XCTAssertEqual(QMKKeycode.label(for: 0x00D0), "M→")   // MS_RGHT
        XCTAssertEqual(QMKKeycode.label(for: 0x00D1), "M1")   // MS_BTN1
        XCTAssertEqual(QMKKeycode.label(for: 0x00D2), "M2")   // MS_BTN2
        XCTAssertEqual(QMKKeycode.label(for: 0x00D3), "M3")   // MS_BTN3
        XCTAssertEqual(QMKKeycode.label(for: 0x00D4), "M4")   // MS_BTN4
        XCTAssertEqual(QMKKeycode.label(for: 0x00D5), "M5")   // MS_BTN5
        XCTAssertEqual(QMKKeycode.label(for: 0x00D6), "M6")   // MS_BTN6
        XCTAssertEqual(QMKKeycode.label(for: 0x00D7), "M7")   // MS_BTN7
        XCTAssertEqual(QMKKeycode.label(for: 0x00D8), "M8")   // MS_BTN8
        XCTAssertEqual(QMKKeycode.label(for: 0x00D9), "WH↑")  // MS_WHLU
        XCTAssertEqual(QMKKeycode.label(for: 0x00DA), "WH↓")  // MS_WHLD
        XCTAssertEqual(QMKKeycode.label(for: 0x00DB), "WH←")  // MS_WHLL
        XCTAssertEqual(QMKKeycode.label(for: 0x00DC), "WH→")  // MS_WHLR
        XCTAssertEqual(QMKKeycode.label(for: 0x00DD), "ACL0") // MS_ACL0
        XCTAssertEqual(QMKKeycode.label(for: 0x00DE), "ACL1") // MS_ACL1
        XCTAssertEqual(QMKKeycode.label(for: 0x00DF), "ACL2") // MS_ACL2
    }

    // MARK: - Custom keycodes (QK_USER_0 = 0x7E40)

    func testCustomKeycodes() {
        XCTAssertEqual(QMKKeycode.label(for: 0x7E40), "L DPI+")   // SV_LEFT_DPI_INC
        XCTAssertEqual(QMKKeycode.label(for: 0x7E41), "L DPI-")   // SV_LEFT_DPI_DEC
        XCTAssertEqual(QMKKeycode.label(for: 0x7E42), "R DPI+")   // SV_RIGHT_DPI_INC
        XCTAssertEqual(QMKKeycode.label(for: 0x7E43), "R DPI-")   // SV_RIGHT_DPI_DEC
        XCTAssertEqual(QMKKeycode.label(for: 0x7E44), "L SCR")    // SV_LEFT_SCROLL_TOGGLE
        XCTAssertEqual(QMKKeycode.label(for: 0x7E45), "R SCR")    // SV_RIGHT_SCROLL_TOGGLE
        XCTAssertEqual(QMKKeycode.label(for: 0x7E46), "RECAL")    // SV_RECALIBRATE_POINTER
        XCTAssertEqual(QMKKeycode.label(for: 0x7E47), "MH TO")    // SV_MH_CHANGE_TIMEOUTS
        XCTAssertEqual(QMKKeycode.label(for: 0x7E48), "CAPWRD")   // SV_CAPS_WORD
        XCTAssertEqual(QMKKeycode.label(for: 0x7E49), "AX SCR")   // SV_AXIS_SCROLL_LOCK
        XCTAssertEqual(QMKKeycode.label(for: 0x7E4A), "23/67")    // SV_TOGGLE_23_67
        XCTAssertEqual(QMKKeycode.label(for: 0x7E4B), "45/67")    // SV_TOGGLE_45_67
        XCTAssertEqual(QMKKeycode.label(for: 0x7E4C), "2x")       // SV_SNIPER_2
        XCTAssertEqual(QMKKeycode.label(for: 0x7E4D), "3x")       // SV_SNIPER_3
        XCTAssertEqual(QMKKeycode.label(for: 0x7E4E), "5x")       // SV_SNIPER_5
        XCTAssertEqual(QMKKeycode.label(for: 0x7E4F), "SCR\nHLD") // SV_SCROLL_HOLD
        XCTAssertEqual(QMKKeycode.label(for: 0x7E50), "SCR\nTGL") // SV_SCROLL_TOGGLE
        XCTAssertEqual(QMKKeycode.label(for: 0x7E51), "STATUS")   // SV_OUTPUT_STATUS
        XCTAssertEqual(QMKKeycode.label(for: 0x7E52), "AUTO\nM")  // SV_TOGGLE_AUTOMOUSE
        XCTAssertEqual(QMKKeycode.label(for: 0x7E53), "TURBO")    // SV_TURBO_SCAN
        XCTAssertEqual(QMKKeycode.label(for: 0x7E54), "NAT\nSCR") // SV_NATURAL_SCROLL_TOGGLE
    }

    // MARK: - Custom / user keycodes

    func testUserKeycodes() {
        XCTAssertEqual(QMKKeycode.label(for: 0x7E00), "U7E00")
        XCTAssertEqual(QMKKeycode.label(for: 0x7E01), "U7E01")
        XCTAssertEqual(QMKKeycode.label(for: 0xFFFF), "UFFFF")
    }

    // MARK: - Fallback hex

    func testFallbackHex() {
        // 0x0064 is not assigned → hex fallback
        XCTAssertEqual(QMKKeycode.label(for: 0x0064), "0064")
    }

    // MARK: - shiftedLabel

    func testShiftedLabelDigits() {
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x1E), "!")
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x1F), "@")
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x20), "#")
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x21), "$")
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x22), "%")
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x23), "^")
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x24), "&")
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x25), "*")
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x26), "(")
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x27), ")")
    }

    func testShiftedLabelPunctuation() {
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x2D), "_")   // minus
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x2E), "+")   // equals
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x2F), "{")   // [
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x30), "}")   // ]
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x31), "|")   // backslash
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x33), ":")   // semicolon
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x34), "\"")  // quote
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x35), "~")   // grave
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x36), "<")   // comma
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x37), ">")   // period
        XCTAssertEqual(QMKKeycode.shiftedLabel(for: 0x38), "?")   // slash
    }

    func testShiftedLabelReturnsNilForLetters() {
        XCTAssertNil(QMKKeycode.shiftedLabel(for: 0x04))  // A
        XCTAssertNil(QMKKeycode.shiftedLabel(for: 0x1D))  // Z
    }

    func testShiftedLabelReturnsNilForNonShiftable() {
        XCTAssertNil(QMKKeycode.shiftedLabel(for: 0x00E0))  // LCTL
        XCTAssertNil(QMKKeycode.shiftedLabel(for: 0x003A))  // F1
        XCTAssertNil(QMKKeycode.shiftedLabel(for: 0x004F))  // Right arrow
        XCTAssertNil(QMKKeycode.shiftedLabel(for: 0x0000))  // KC_NO
    }

    // MARK: - modsLabel

    func testModsLabel() {
        XCTAssertEqual(QMKKeycode.modsLabel(0x00), "")
        XCTAssertEqual(QMKKeycode.modsLabel(0x01), "C")
        XCTAssertEqual(QMKKeycode.modsLabel(0x02), "S")
        XCTAssertEqual(QMKKeycode.modsLabel(0x04), "A")
        XCTAssertEqual(QMKKeycode.modsLabel(0x08), "⌘")
        XCTAssertEqual(QMKKeycode.modsLabel(0x05), "C+A")   // C | A
        XCTAssertEqual(QMKKeycode.modsLabel(0x0F), "C+S+A+⌘")
    }
}
