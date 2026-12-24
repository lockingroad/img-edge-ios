import XCTest
@testable import ImgEdge

final class CatalogTests: XCTestCase {
    func testAndroidCatalogCoverageAndHonestCapabilities() {
        XCTAssertEqual(FeatureCatalog.all.count, 26)
        XCTAssertEqual(Set(FeatureCatalog.all.map(\.id)).count, 26)
        XCTAssertEqual(FeatureCatalog.all.first(where: { $0.id == "insightface" })?.capability, .approximate)
        XCTAssertNil(FeatureCatalog.all.first(where: { $0.id == "bisenet_face_parsing" })?.operation)
        XCTAssertEqual(FeatureCatalog.all.first(where: { $0.id == "real_esrgan" })?.capability, .approximate)
    }
}
