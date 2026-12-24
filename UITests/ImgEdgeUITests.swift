import XCTest

final class ImgEdgeUITests: XCTestCase {
    func testCatalogSearchAndFaceWorkbench() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["feature_blazeface"].waitForExistence(timeout: 10))
        app.buttons["feature_blazeface"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["workbenchCanvas"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["processingStatus"].waitForExistence(timeout: 10))
        app.buttons["runFeature"].tap()
        XCTAssertTrue(app.switches["compareToggle"].exists)
        app.buttons["backToCatalog"].tap()
        XCTAssertTrue(app.buttons["feature_blazeface"].exists)
    }

    func testMakeupUsesFaceLandmarks() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["feature_bisenet_face_parsing"].tap()
        XCTAssertTrue(app.buttons["runFeature"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["处理工作台"].exists)
    }

    func testLocalRetouchInteraction() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["修复与增强"].tap()
        XCTAssertTrue(app.buttons["feature_migan_lama"].waitForExistence(timeout: 10))
        app.buttons["feature_migan_lama"].tap()
        let canvas = app.descendants(matching: .any)["workbenchCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)).press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5)))
        app.buttons["runFeature"].tap()
        XCTAssertTrue(app.buttons["clearBrush"].exists)
        XCTAssertTrue(app.staticTexts["processingStatus"].waitForExistence(timeout: 10))
    }

    func testFavoritesFilter() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["favorite_blazeface"].tap()
        app.buttons["favoritesFilter"].tap()
        XCTAssertTrue(app.buttons["feature_blazeface"].exists)
    }
}
