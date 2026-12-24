import UIKit
import XCTest
@testable import ImgEdge

final class CatalogTests: XCTestCase {
    func testAndroidCatalogCoverageAndHonestCapabilities() {
        XCTAssertEqual(FeatureCatalog.all.count, 26)
        XCTAssertEqual(Set(FeatureCatalog.all.map(\.id)).count, 26)
        XCTAssertEqual(FeatureCatalog.all.first(where: { $0.id == "insightface" })?.capability, .approximate)
        XCTAssertEqual(FeatureCatalog.all.filter(\.isRunnable).count, 26)
        XCTAssertEqual(FeatureCatalog.all.first(where: { $0.id == "real_esrgan" })?.capability, .approximate)
    }

    func testLocalAlgorithmsProduceActualOutputs() throws {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32))
        let image = renderer.image { context in
            UIColor.blue.setFill(); context.fill(CGRect(x: 0, y: 0, width: 16, height: 32))
            UIColor.red.setFill(); context.fill(CGRect(x: 16, y: 0, width: 16, height: 32))
        }
        let cutout = try XCTUnwrap(LocalAlgorithms.pointCutout(image, at: CGPoint(x: 0.25, y: 0.5), tolerance: 0.2))
        XCTAssertNotNil(cutout.pngData())
        let repaired = try XCTUnwrap(LocalAlgorithms.inpaint(image, strokes: [[CGPoint(x: 0.5, y: 0.5)]], brush: 0.5))
        XCTAssertNotNil(repaired.cgImage)
        XCTAssertNotNil(LocalAlgorithms.bodyWarp(image, strength: 0.5, lockedMask: nil))
        XCTAssertEqual(LocalAlgorithms.similarity(image, samples: [("同一图片", image)]).count, 1)
        XCTAssertTrue(LocalAlgorithms.quality(image).first?.contains("评分") == true)
    }
}
