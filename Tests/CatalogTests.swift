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
        let otherSide = try XCTUnwrap(LocalAlgorithms.pointCutout(image, at: CGPoint(x: 0.75, y: 0.5), tolerance: 0.2))
        let leftPixels = try XCTUnwrap(PixelImage(cutout))
        let rightPixels = try XCTUnwrap(PixelImage(otherSide))
        let leftIndex = (16 * 32 + 8) * 4 + 3
        let rightIndex = (16 * 32 + 24) * 4 + 3
        XCTAssertGreaterThan(leftPixels.rgba[leftIndex], leftPixels.rgba[rightIndex])
        XCTAssertGreaterThan(rightPixels.rgba[rightIndex], rightPixels.rgba[leftIndex])
        let repaired = try XCTUnwrap(LocalAlgorithms.inpaint(image, strokes: [[CGPoint(x: 0.5, y: 0.5)]], brush: 0.5))
        XCTAssertNotNil(repaired.cgImage)
        XCTAssertNotNil(LocalAlgorithms.bodyWarp(image, strength: 0.5, lockedMask: nil))
        XCTAssertEqual(LocalAlgorithms.similarity(image, samples: [("同一图片", image)]).count, 1)
        XCTAssertTrue(LocalAlgorithms.quality(image).first?.contains("评分") == true)
    }
    func testAllAndroidEntriesProduceWorkbenchOutput() throws {
        for feature in FeatureCatalog.all {
            let source = try XCTUnwrap(ImageEngine.sampleImage(named: feature.sample), "Missing sample for \(feature.id)")
            let sample = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 320)).image { _ in
                source.draw(in: CGRect(x: 0, y: 0, width: 320, height: 320))
            }
            let result = try ImageEngine.process(
                sample, feature: feature, amount: 0.5,
                point: CGPoint(x: 0.5, y: 0.5),
                strokes: [[CGPoint(x: 0.45, y: 0.5), CGPoint(x: 0.55, y: 0.5)]],
                lockBackground: false
            )
            XCTAssertFalse(result.status.isEmpty, "No status for \(feature.id)")
            XCTAssertNotEqual(result.status, "图片不可用", "Sample failed for \(feature.id)")
            let operation = try XCTUnwrap(feature.operation)
            switch operation {
            case .pointCutout, .sky, .bodyWarp, .inpaint,
                 .exposure, .night, .color, .whiteBalance, .noise, .sharpen, .upscale, .blur:
                XCTAssertNotNil(result.image, "No image produced by \(feature.id)")
            case .quality, .similarity:
                XCTAssertFalse(result.details.isEmpty, "No details produced by \(feature.id)")
            default:
                break
            }
        }
    }

}
