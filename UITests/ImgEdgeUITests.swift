import XCTest

final class ImgEdgeUITests: XCTestCase {
    func testCatalogSearchAndFaceWorkbench() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["feature_blazeface"].waitForExistence(timeout: 10))
        app.buttons["feature_blazeface"].tap()
        XCTAssertTrue(app.images["workbenchCanvas"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["processingStatus"].waitForExistence(timeout: 10))
        app.buttons["runFeature"].tap()
        XCTAssertTrue(app.switches["compareToggle"].exists)
        app.buttons["backToCatalog"].tap()
        XCTAssertTrue(app.buttons["feature_blazeface"].exists)
    }

    func testUnavailableFeatureDoesNotPretendToRun() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["feature_bisenet_face_parsing"].tap()
        XCTAssertTrue(app.staticTexts["暂不可运行：需经过授权的端侧模型与适配。"].exists)
        XCTAssertFalse(app.buttons["runFeature"].exists)
    }

    func testFavoritesFilter() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["favorite_blazeface"].tap()
        app.buttons["favoritesFilter"].tap()
        XCTAssertTrue(app.buttons["feature_blazeface"].exists)
    }
}
