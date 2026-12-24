import XCTest
@testable import PrintFamilyPhoto

final class PhotoPagerTests: XCTestCase {
    func testSwipingFollowsTheGridOrderAndStopsAtBothEnds() {
        let pager = PhotoPager(count: 3, index: 1)
        XCTAssertEqual(pager.page(-1, from: 1), 0)
        XCTAssertEqual(pager.page(1, from: 1), 2)
        XCTAssertNil(pager.page(-1, from: 0))
        XCTAssertNil(pager.page(1, from: 2))
    }

    func testSinglePhotoHasNoNeighbour() {
        let pager = PhotoPager(count: 1, index: 0)
        XCTAssertNil(pager.page(-1, from: 0))
        XCTAssertNil(pager.page(1, from: 0))
    }

    func testShownPageChangesOnlyWithinThePhotos() {
        var pager = PhotoPager(count: 3, index: 0)
        pager.show(2)
        XCTAssertEqual(pager.index, 2)
        pager.show(3)
        pager.show(-1)
        XCTAssertEqual(pager.index, 2)
    }

    func testStartingPageIsKeptWithinThePhotos() {
        XCTAssertEqual(PhotoPager(count: 3, index: 7).index, 2)
        XCTAssertEqual(PhotoPager(count: 3, index: -1).index, 0)
        XCTAssertEqual(PhotoPager(count: 0, index: 2).index, 0)
        XCTAssertNil(PhotoPager(count: 0, index: 0).page(1, from: 0))
    }
}
