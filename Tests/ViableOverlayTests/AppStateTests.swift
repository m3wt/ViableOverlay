import XCTest
@testable import ViableOverlayCore

final class AppStateTests: XCTestCase {

    private let persistedKeys = [
        "showHUD", "hudOpacity", "keyOpacity", "hudScale", "layerNames", "hudAnchor"
    ]

    override func setUp() {
        super.setUp()
        let d = UserDefaults.standard
        for key in persistedKeys { d.removeObject(forKey: key) }
    }

    override func tearDown() {
        let d = UserDefaults.standard
        for key in persistedKeys { d.removeObject(forKey: key) }
        super.tearDown()
    }

    // MARK: - HUDAnchor clamping

    func testHUDAnchorClampsToUnitRange() {
        let a = HUDAnchor(fx: -0.5, fy: 1.5)
        XCTAssertEqual(a.fx, 0.0)
        XCTAssertEqual(a.fy, 1.0)
    }

    func testHUDAnchorPassesThroughValidValues() {
        let a = HUDAnchor(fx: 0.3, fy: 0.7)
        XCTAssertEqual(a.fx, 0.3)
        XCTAssertEqual(a.fy, 0.7)
    }

    func testHUDAnchorEdgeValues() {
        let a = HUDAnchor(fx: 0.0, fy: 1.0)
        XCTAssertEqual(a.fx, 0.0)
        XCTAssertEqual(a.fy, 1.0)
    }

    // MARK: - Default values (no UserDefaults set)

    func testDefaultValues() {
        let state = AppState()
        XCTAssertFalse(state.showHUD)
        XCTAssertEqual(state.hudOpacity, 0.0)
        XCTAssertEqual(state.keyOpacity, 1.0)
        XCTAssertEqual(state.hudScale, 1.0)
        XCTAssertTrue(state.layerNames.isEmpty)
        XCTAssertNil(state.hudAnchor)
    }

    // MARK: - Save / load round-trip

    func testSaveLoadRoundTrip() {
        let original = AppState()
        original.showHUD = true
        original.hudOpacity = 0.75
        original.keyOpacity = 0.5
        original.hudScale = 1.25
        original.save()

        let restored = AppState()
        XCTAssertTrue(restored.showHUD)
        XCTAssertEqual(restored.hudOpacity, 0.75)
        XCTAssertEqual(restored.keyOpacity, 0.5)
        XCTAssertEqual(restored.hudScale, 1.25)
    }

    func testLayerNamesRoundTrip() {
        let original = AppState()
        original.layerNames = [0: "Base", 3: "Nav", 5: "Mouse"]
        original.save()

        let restored = AppState()
        XCTAssertEqual(restored.layerNames, [0: "Base", 3: "Nav", 5: "Mouse"])
    }

    func testHudAnchorRoundTrip() {
        let original = AppState()
        original.hudAnchor = HUDAnchor(fx: 0.25, fy: 0.80)
        original.save()

        let restored = AppState()
        XCTAssertEqual(restored.hudAnchor, HUDAnchor(fx: 0.25, fy: 0.80))
    }

    func testHudAnchorNilRoundTrip() {
        let original = AppState()
        original.hudAnchor = HUDAnchor(fx: 0.5, fy: 0.5)
        original.save()

        // Now clear it
        original.hudAnchor = nil
        original.save()

        let restored = AppState()
        XCTAssertNil(restored.hudAnchor)
    }

    // MARK: - displayName

    func testDisplayNameWithoutCustomName() {
        let state = AppState()
        state.currentLayer = 2
        XCTAssertEqual(state.displayName, "Layer 2")
    }

    func testDisplayNameWithCustomName() {
        let state = AppState()
        state.currentLayer = 1
        state.layerNames = [1: "Nav"]
        XCTAssertEqual(state.displayName, "Layer 1 · Nav")
    }
}
