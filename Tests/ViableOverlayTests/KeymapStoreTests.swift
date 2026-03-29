import XCTest
@testable import ViableOverlayCore

final class KeymapStoreTests: XCTestCase {

    // MARK: - Big-endian decoding

    func testBigEndianDecode() {
        // 1 layer, 1×1 matrix. Keycode 0x0004 (KC_A) stored big-endian: [0x00, 0x04]
        let buf = Data([0x00, 0x04])
        let store = KeymapStore(layerCount: 1, rows: 1, cols: 1, rawBuffer: buf)
        XCTAssertEqual(store.keycode(layer: 0, row: 0, col: 0), 0x0004)
    }

    func testBigEndianHighByte() {
        // Keycode 0x5223 (MO(3)): bytes [0x52, 0x23]
        let buf = Data([0x52, 0x23])
        let store = KeymapStore(layerCount: 1, rows: 1, cols: 1, rawBuffer: buf)
        XCTAssertEqual(store.keycode(layer: 0, row: 0, col: 0), 0x5223)
    }

    // MARK: - Multi-layer indexing

    func testMultiLayerIndexing() {
        // 2 layers, 1×2 matrix (2 keys/layer, 4 bytes/layer)
        // Layer 0: key(0,0)=0x0004(A), key(0,1)=0x0005(B)
        // Layer 1: key(0,0)=0x5223(MO3), key(0,1)=0x0001(▽)
        let buf = Data([
            0x00, 0x04,  // L0 key(0,0) = KC_A
            0x00, 0x05,  // L0 key(0,1) = KC_B
            0x52, 0x23,  // L1 key(0,0) = MO(3)
            0x00, 0x01,  // L1 key(0,1) = KC_TRANSPARENT
        ])
        let store = KeymapStore(layerCount: 2, rows: 1, cols: 2, rawBuffer: buf)

        XCTAssertEqual(store.keycode(layer: 0, row: 0, col: 0), 0x0004)
        XCTAssertEqual(store.keycode(layer: 0, row: 0, col: 1), 0x0005)
        XCTAssertEqual(store.keycode(layer: 1, row: 0, col: 0), 0x5223)
        XCTAssertEqual(store.keycode(layer: 1, row: 0, col: 1), 0x0001)
    }

    func testRowColAddressing() {
        // 1 layer, 2×3 matrix (6 keys)
        // Row-major layout: [row0col0, row0col1, row0col2, row1col0, row1col1, row1col2]
        var bytes = Data(repeating: 0, count: 12)
        // key(1,2) is at index row*cols+col = 1*3+2 = 5, byte offset = 10
        bytes[10] = 0x00
        bytes[11] = 0x28  // KC_ENTER
        let store = KeymapStore(layerCount: 1, rows: 2, cols: 3, rawBuffer: bytes)
        XCTAssertEqual(store.keycode(layer: 0, row: 1, col: 2), 0x0028)
    }

    // MARK: - Boundary / out-of-bounds

    func testOutOfBoundsLayer() {
        let buf = Data([0x00, 0x04])
        let store = KeymapStore(layerCount: 1, rows: 1, cols: 1, rawBuffer: buf)
        XCTAssertEqual(store.keycode(layer: -1, row: 0, col: 0), 0)
        XCTAssertEqual(store.keycode(layer: 1,  row: 0, col: 0), 0)
    }

    func testOutOfBoundsRowCol() {
        let buf = Data([0x00, 0x04])
        let store = KeymapStore(layerCount: 1, rows: 1, cols: 1, rawBuffer: buf)
        XCTAssertEqual(store.keycode(layer: 0, row: 1, col: 0), 0)
        XCTAssertEqual(store.keycode(layer: 0, row: 0, col: 1), 0)
    }

    func testUndersizedBuffer() {
        // Buffer too short — missing bytes for key(0,1); should return 0 for that key
        let buf = Data([0x00, 0x04])  // only 2 bytes, but 1×2 needs 4
        let store = KeymapStore(layerCount: 1, rows: 1, cols: 2, rawBuffer: buf)
        XCTAssertEqual(store.keycode(layer: 0, row: 0, col: 0), 0x0004)
        XCTAssertEqual(store.keycode(layer: 0, row: 0, col: 1), 0x0000)
    }

    // MARK: - Properties

    func testProperties() {
        let store = KeymapStore(layerCount: 3, rows: 4, cols: 5,
                                rawBuffer: Data(repeating: 0, count: 3 * 4 * 5 * 2))
        XCTAssertEqual(store.layerCount, 3)
        XCTAssertEqual(store.matrixRows, 4)
        XCTAssertEqual(store.matrixCols, 5)
    }
}
