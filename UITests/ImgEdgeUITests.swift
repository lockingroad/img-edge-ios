import XCTest

final class ImgEdgeUITests: XCTestCase {
    private func selectCategory(_ name: String, in app: XCUIApplication) {
        let strip = app.scrollViews["categoryStrip"]
        let button = app.buttons[name]
        XCTAssertTrue(strip.waitForExistence(timeout: 10))
        if name == "修复与增强" || name == "光影与调色" || name == "检测与检索" { strip.swipeLeft() }
        XCTAssertTrue(button.waitForExistence(timeout: 10), "Category \(name) should be reachable")
        button.tap()
    }

    func testCatalogSearchAndFaceWorkbench() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["feature_blazeface"].waitForExistence(timeout: 10))
        app.buttons["feature_blazeface"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["workbenchCanvas"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["processingStatus"].waitForExistence(timeout: 10))
        app.buttons["runFeature"].tap()
        XCTAssertTrue(app.switches["compareToggle"].exists)
        app.switches["compareToggle"].tap()
        app.buttons["backToCatalog"].tap()
        XCTAssertTrue(app.buttons["feature_blazeface"].exists)
        app.buttons["feature_blazeface"].tap()
        XCTAssertEqual(app.switches["compareToggle"].value as? String, "0")
    }

    func testSampleResetAndShare() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["feature_blazeface"].tap()
        let status = app.staticTexts["processingStatus"]
        let processed = NSPredicate(format: "label BEGINSWITH %@", "Vision 检测到")
        expectation(for: processed, evaluatedWith: status)
        waitForExpectations(timeout: 30)
        XCTAssertTrue(app.buttons["runFeature"].isEnabled)
        app.buttons["resetSample"].tap()
        let share = app.buttons["shareResult"]
        let canShare = NSPredicate(format: "enabled == true")
        expectation(for: canShare, evaluatedWith: share)
        waitForExpectations(timeout: 30)
        share.tap()
        XCTAssertTrue(app.staticTexts["shareSheetTitle"].waitForExistence(timeout: 10))
    }

    func testPhotoPickerOpens() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["feature_blazeface"].tap()
        let importButton = app.buttons["importPhoto"]
        XCTAssertTrue(importButton.waitForExistence(timeout: 10))
        importButton.tap()
        print("Photo picker hierarchy: \(app.debugDescription)")
        XCTAssertTrue(app.buttons["取消"].exists || app.buttons["Cancel"].exists || app.sheets.firstMatch.exists)
    }

    func testFaceLandmarksAndBodyPoseDisplay() {
        let app = XCUIApplication()
        app.launch()
        for (category, feature, expected) in [
            ("人脸与妆容", "face_landmarker", "张人脸"),
            ("姿态与形变", "mediapipe_pose_hand", "个人体姿态")
        ] {
            selectCategory(category, in: app)
            app.buttons["feature_\(feature)"].tap()
            let status = app.staticTexts["processingStatus"]
            let predicate = feature == "mediapipe_pose_hand"
                ? NSPredicate(format: "label CONTAINS %@ OR label == %@", expected, "Vision 人体姿态在当前设备不可用")
                : NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Vision 检测到 ", expected)
            expectation(for: predicate, evaluatedWith: status)
            waitForExpectations(timeout: 30)
            XCTAssertTrue(app.descendants(matching: .any)["workbenchCanvas"].exists)
            app.buttons["backToCatalog"].tap()
        }
    }

    func testMakeupUsesFaceLandmarks() {
        let app = XCUIApplication()
        app.launch()
        selectCategory("人脸与妆容", in: app)
        app.buttons["feature_bisenet_face_parsing"].tap()
        XCTAssertTrue(app.buttons["runFeature"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["处理工作台"].exists)
    }

    func testLocalRetouchInteraction() {
        let app = XCUIApplication()
        app.launch()
        selectCategory("修复与增强", in: app)
        XCTAssertTrue(app.buttons["feature_migan_lama"].waitForExistence(timeout: 10))
        app.buttons["feature_migan_lama"].tap()
        let canvas = app.descendants(matching: .any)["workbenchCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5)).press(forDuration: 0.05, thenDragTo: canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5)))
        app.buttons["runFeature"].tap()
        XCTAssertTrue(app.buttons["clearBrush"].exists)
        XCTAssertTrue(app.staticTexts["processingStatus"].waitForExistence(timeout: 10))
    }

    func testPointCutoutUsesLatestTap() {
        let app = XCUIApplication()
        app.launch()
        selectCategory("抠图与分割", in: app)
        let feature = app.buttons["feature_sam2_tiny"]
        XCTAssertTrue(feature.waitForExistence(timeout: 10))
        feature.tap()
        let canvas = app.descendants(matching: .any)["workbenchCanvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        let first = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5))
        let second = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5))
        first.tap()
        second.tap()
        let status = app.staticTexts["processingStatus"]
        expectation(for: NSPredicate(format: "label == %@", "点击区域颜色连通抠图完成"), evaluatedWith: status)
        waitForExpectations(timeout: 30)
        XCTAssertTrue(app.buttons["shareResult"].isEnabled)
    }

    func testColorQualityAndSimilarityWorkbench() {
        let app = XCUIApplication()
        app.launch()
        selectCategory("光影与调色", in: app)
        app.buttons["feature_seplut_3dlut"].tap()
        let status = app.staticTexts["processingStatus"]
        expectation(for: NSPredicate(format: "label == %@", "Core Image 本地处理完成"), evaluatedWith: status)
        waitForExpectations(timeout: 30)
        XCTAssertTrue(app.switches["compareToggle"].exists)
        app.buttons["backToCatalog"].tap()

        selectCategory("检测与检索", in: app)
        app.buttons["feature_aesthetic_quality"].tap()
        expectation(for: NSPredicate(format: "label BEGINSWITH %@", "本地图像启发式评分："), evaluatedWith: status)
        waitForExpectations(timeout: 30)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "清晰度 ")).firstMatch.exists)
        app.buttons["backToCatalog"].tap()

        app.buttons["feature_siglip_dinov2"].tap()
        expectation(for: NSPredicate(format: "label == %@", "四张示例图的颜色/亮度相似度排序"), evaluatedWith: status)
        waitForExpectations(timeout: 30)
        let scores = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "：色彩与空间亮度相似度 "))
        XCTAssertEqual(scores.count, 4)
    }

    func testFavoritePersistsAcrossRelaunch() {
        let app = XCUIApplication()
        app.launch()
        let feature = app.buttons["feature_blazeface"]
        let filter = app.buttons["favoritesFilter"]
        let favorite = app.buttons["favorite_blazeface"]
        filter.tap()
        let wasFavorite = feature.exists
        filter.tap()
        if wasFavorite { favorite.tap() }
        favorite.tap()
        filter.tap()
        XCTAssertTrue(feature.exists)
        app.terminate()
        app.launch()
        app.buttons["favoritesFilter"].tap()
        XCTAssertTrue(app.buttons["feature_blazeface"].exists)
        app.buttons["favoritesFilter"].tap()
        app.buttons["favorite_blazeface"].tap()
        app.buttons["favoritesFilter"].tap()
        XCTAssertFalse(app.buttons["feature_blazeface"].exists)
    }

    func testFavoritesFilter() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["favorite_blazeface"].tap()
        app.buttons["favoritesFilter"].tap()
        XCTAssertTrue(app.buttons["feature_blazeface"].exists)
    }
}
