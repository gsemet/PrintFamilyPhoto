import CoreGraphics
import XCTest
@testable import PrintFamilyPhoto

final class PhotoGridLayoutTests: XCTestCase {
    func testColumnCountAdaptsFromPhoneToDuoAndPad() {
        // iPhone portrait and iPhone Duo folded
        XCTAssertEqual(PhotoCollectionGridView.columnCount(for: 375), 3)
        XCTAssertEqual(PhotoCollectionGridView.columnCount(for: 430), 3)
        // Compact landscape / narrow split
        XCTAssertEqual(PhotoCollectionGridView.columnCount(for: 560), 4)
        // iPhone Duo unfolded / iPhone landscape / iPad mini portrait
        XCTAssertEqual(PhotoCollectionGridView.columnCount(for: 744), 5)
        XCTAssertEqual(PhotoCollectionGridView.columnCount(for: 834), 5)
        // iPad 11-inch landscape / 13-inch portrait
        XCTAssertEqual(PhotoCollectionGridView.columnCount(for: 1024), 6)
        // iPad 13-inch landscape
        XCTAssertEqual(PhotoCollectionGridView.columnCount(for: 1366), 7)
    }
}
