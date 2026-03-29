import XCTest
@testable import ViableOverlayCore

final class KeyboardLayoutTests: XCTestCase {

    // MARK: - Helpers

    /// Build JSON data from a dictionary literal.
    private func jsonData(_ dict: [String: Any]) -> Data {
        try! JSONSerialization.data(withJSONObject: dict)
    }

    // MARK: - VIA keymap format

    func testVIASimpleParse() throws {
        // 2-key layout: "0,0" at (0,0) and "0,1" at (1,0)
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 2],
            "layouts": ["keymap": [["0,0", "0,1"]]]
        ]
        let layout = KeyboardLayout.parse(from: jsonData(json))
        XCTAssertNotNil(layout)
        XCTAssertEqual(layout!.keys.count, 2)
        XCTAssertEqual(layout!.matrixRows, 1)
        XCTAssertEqual(layout!.matrixCols, 2)

        let k0 = layout!.keys[0]
        XCTAssertEqual(k0.x, 0); XCTAssertEqual(k0.y, 0)
        XCTAssertEqual(k0.row, 0); XCTAssertEqual(k0.col, 0)

        let k1 = layout!.keys[1]
        XCTAssertEqual(k1.x, 1); XCTAssertEqual(k1.y, 0)
        XCTAssertEqual(k1.row, 0); XCTAssertEqual(k1.col, 1)
    }

    func testVIAMultiRowLayout() throws {
        let json: [String: Any] = [
            "matrix": ["rows": 2, "cols": 2],
            "layouts": ["keymap": [
                ["0,0", "0,1"],
                ["1,0", "1,1"],
            ]]
        ]
        let layout = KeyboardLayout.parse(from: jsonData(json))!
        XCTAssertEqual(layout.keys.count, 4)
        // Second row starts at y=1
        let row1key0 = layout.keys.first(where: { $0.row == 1 && $0.col == 0 })!
        XCTAssertEqual(row1key0.y, 1.0)
        XCTAssertEqual(row1key0.x, 0.0)
    }

    func testVIAKeyWidthFromProps() throws {
        // {"w": 2} before a key makes it 2u wide
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 2],
            "layouts": ["keymap": [[["w": 2], "0,0", "0,1"]]]
        ]
        let layout = KeyboardLayout.parse(from: jsonData(json))!
        let wideKey = layout.keys.first(where: { $0.col == 0 })!
        XCTAssertEqual(wideKey.w, 2.0)
        // Next key starts after the 2u key
        let nextKey = layout.keys.first(where: { $0.col == 1 })!
        XCTAssertEqual(nextKey.x, 2.0)
    }

    func testVIAXOffsetFromProps() throws {
        // {"x": 0.5} shifts the next key right by 0.5u
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 2],
            "layouts": ["keymap": [["0,0", ["x": 0.5], "0,1"]]]
        ]
        let layout = KeyboardLayout.parse(from: jsonData(json))!
        let shiftedKey = layout.keys.first(where: { $0.col == 1 })!
        XCTAssertEqual(shiftedKey.x, 1.5, accuracy: 0.001)
    }

    func testVIADeadKeySkipped() throws {
        // {"d": true} marks next key as dead (non-physical), should be skipped
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 2],
            "layouts": ["keymap": [[["d": true], "0,0", "0,1"]]]
        ]
        let layout = KeyboardLayout.parse(from: jsonData(json))!
        // Only 0,1 should appear — 0,0 is dead
        XCTAssertEqual(layout.keys.count, 1)
        XCTAssertEqual(layout.keys[0].col, 1)
    }

    func testVIADeadKeyIntVariant() throws {
        // {"d": 1} should also mark the key as dead
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 2],
            "layouts": ["keymap": [[["d": 1], "0,0", "0,1"]]]
        ]
        let layout = KeyboardLayout.parse(from: jsonData(json))!
        XCTAssertEqual(layout.keys.count, 1)
    }

    func testVIALabelWithNewlines() throws {
        // VIA labels sometimes have extra info after newlines: "0,0\nsome_label\n\nN,M"
        // Only the first component should be used for matrix pos
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 1],
            "layouts": ["keymap": [["0,0\nsome_label\n\n5,5"]]]
        ]
        let layout = KeyboardLayout.parse(from: jsonData(json))!
        XCTAssertEqual(layout.keys.count, 1)
        XCTAssertEqual(layout.keys[0].row, 0)
        XCTAssertEqual(layout.keys[0].col, 0)
    }

    func testVIANSNumberCasting() throws {
        // JSON integers must be cast via NSNumber — verify x/y/w/h work
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 1],
            "layouts": ["keymap": [[["x": 1, "y": 2, "w": 3, "h": 4], "0,0"]]]
        ]
        let layout = KeyboardLayout.parse(from: jsonData(json))!
        let key = layout.keys[0]
        XCTAssertEqual(key.x, 1.0)
        XCTAssertEqual(key.y, 2.0)
        XCTAssertEqual(key.w, 3.0)
        XCTAssertEqual(key.h, 4.0)
    }

    // MARK: - Invalid JSON / empty

    func testEmptyJSONReturnsNil() {
        let layout = KeyboardLayout.parse(from: Data("{}".utf8))
        XCTAssertNil(layout)
    }

    func testInvalidDataReturnsNil() {
        let layout = KeyboardLayout.parse(from: Data("not json".utf8))
        XCTAssertNil(layout)
    }

    // MARK: - Width / height computed properties

    func testWidthHeight() throws {
        let json: [String: Any] = [
            "matrix": ["rows": 2, "cols": 2],
            "layouts": ["keymap": [
                ["0,0", "0,1"],
                ["1,0", "1,1"],
            ]]
        ]
        let layout = KeyboardLayout.parse(from: jsonData(json))!
        // 2 keys wide (each 1u), 2 rows tall
        XCTAssertEqual(layout.width, 2.0, accuracy: 0.001)
        XCTAssertEqual(layout.height, 2.0, accuracy: 0.001)
    }

    // MARK: - Fragment format

    func testFragmentDefaultSelection() throws {
        // One instance with fragment_options; first option is the default
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 2],
            "fragments": [
                "frag_a": ["kle": [["a", "b"]]],
                "frag_b": ["kle": [["c", "d", "e"]]],
            ],
            "composition": [
                "instances": [[
                    "fragment_options": [
                        ["fragment": "frag_a", "matrix_map": [[0, 0], [0, 1]],
                         "placement": ["x": 0, "y": 0], "default": true],
                        ["fragment": "frag_b", "matrix_map": [[0, 0], [0, 1], [0, 0]],
                         "placement": ["x": 0, "y": 0]],
                    ]
                ]]
            ]
        ]
        // No fragment selections → should pick the one with "default": true → frag_a (2 keys)
        let layout = KeyboardLayout.parse(from: jsonData(json), fragmentSelections: [0xFF])!
        XCTAssertEqual(layout.keys.count, 2)
    }

    func testFragmentOptionIndexSelection() throws {
        // EEPROM stores option index (0-based), not fragment "id" field
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 3],
            "fragments": [
                "frag_small": ["kle": [["a", "b"]]],
                "frag_large": ["kle": [["c", "d", "e"]]],
            ],
            "composition": [
                "instances": [[
                    "fragment_options": [
                        // index 0 → frag_small (2 keys)
                        ["fragment": "frag_small", "matrix_map": [[0, 0], [0, 1]],
                         "placement": ["x": 0, "y": 0]],
                        // index 1 → frag_large (3 keys)
                        ["fragment": "frag_large", "matrix_map": [[0, 0], [0, 1], [0, 2]],
                         "placement": ["x": 0, "y": 0]],
                    ]
                ]]
            ]
        ]

        // Select option index 1 → frag_large (3 keys)
        let layout1 = KeyboardLayout.parse(from: jsonData(json), fragmentSelections: [1])!
        XCTAssertEqual(layout1.keys.count, 3)

        // Select option index 0 → frag_small (2 keys)
        let layout0 = KeyboardLayout.parse(from: jsonData(json), fragmentSelections: [0])!
        XCTAssertEqual(layout0.keys.count, 2)
    }

    func testFragmentMultipleInstances() throws {
        // Two independent instances, each with their own option selected
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 4],
            "fragments": [
                "left_2":  ["kle": [["a", "b"]]],
                "left_3":  ["kle": [["a", "b", "c"]]],
                "right_2": ["kle": [["x", "y"]]],
                "right_3": ["kle": [["x", "y", "z"]]],
            ],
            "composition": [
                "instances": [
                    // Instance 0: left cluster
                    ["fragment_options": [
                        ["fragment": "left_2",  "matrix_map": [[0,0],[0,1]],        "placement": ["x":0,"y":0]],
                        ["fragment": "left_3",  "matrix_map": [[0,0],[0,1],[0,2]],  "placement": ["x":0,"y":0]],
                    ]],
                    // Instance 1: right cluster
                    ["fragment_options": [
                        ["fragment": "right_2", "matrix_map": [[0,2],[0,3]],        "placement": ["x":3,"y":0]],
                        ["fragment": "right_3", "matrix_map": [[0,1],[0,2],[0,3]], "placement": ["x":3,"y":0]],
                    ]],
                ]
            ]
        ]
        // Select left_3 (index 1) + right_2 (index 0) → 3 + 2 = 5 keys
        let layout = KeyboardLayout.parse(from: jsonData(json), fragmentSelections: [1, 0])!
        XCTAssertEqual(layout.keys.count, 5)
    }

    func testFragmentKLEMismatchSkipped() throws {
        // KLE positions (2 keys) don't match matrix_map (3 entries) → instance skipped
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 3],
            "fragments": [
                "frag_a": ["kle": [["a", "b"]]],  // 2 KLE keys
            ],
            "composition": [
                "instances": [[
                    "fragment": "frag_a",
                    "matrix_map": [[0,0],[0,1],[0,2]],  // 3 entries — mismatch!
                    "placement": ["x": 0, "y": 0],
                ]]
            ]
        ]
        let layout = KeyboardLayout.parse(from: jsonData(json), fragmentSelections: [])
        XCTAssertNil(layout)  // no keys → nil
    }

    func testFragmentPlacementOffset() throws {
        // Fragment placed at x=5, y=2; keys inside fragment at local (0,0) and (1,0)
        let json: [String: Any] = [
            "matrix": ["rows": 1, "cols": 2],
            "fragments": [
                "frag": ["kle": [["a", "b"]]],
            ],
            "composition": [
                "instances": [[
                    "fragment": "frag",
                    "matrix_map": [[0,0],[0,1]],
                    "placement": ["x": 5, "y": 2],
                ]]
            ]
        ]
        let layout = KeyboardLayout.parse(from: jsonData(json))!
        XCTAssertEqual(layout.keys[0].x, 5.0)
        XCTAssertEqual(layout.keys[0].y, 2.0)
        XCTAssertEqual(layout.keys[1].x, 6.0)  // fragment local x=1, plus offset 5
        XCTAssertEqual(layout.keys[1].y, 2.0)
    }
}
