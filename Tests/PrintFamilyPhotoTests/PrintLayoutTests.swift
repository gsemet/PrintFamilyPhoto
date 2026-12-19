import XCTest
@testable import PrintFamilyPhoto

final class PrintLayoutTests: XCTestCase {
    private let page = CGSize(width: 288, height: 432)

    func testPhotoStaysInsidePageAndAboveDate() {
        let layout = PrintLayout(pageSize: page, photoSize: CGSize(width: 4000, height: 3000))
        XCTAssertTrue(layout.pageRect.contains(layout.photoRect))
        XCTAssertLessThanOrEqual(layout.photoRect.maxY, layout.dateRect.minY)
    }

    func testLayoutInsidePageForEveryPaperFormat() {
        let photos = [CGSize(width: 4000, height: 3000), CGSize(width: 3000, height: 4000),
                      CGSize(width: 3000, height: 3000)]
        for format in PaperFormat.allCases {
            for photo in photos {
                let layout = PrintLayout(pageSize: format.size, photoSize: photo)
                let context = "\(format.rawValue) \(photo)"
                XCTAssertTrue(layout.pageRect.contains(layout.photoRect), context)
                XCTAssertTrue(layout.pageRect.contains(layout.dateRect), context)
                XCTAssertLessThanOrEqual(layout.photoRect.maxY, layout.dateRect.minY, context)
                XCTAssertEqual(layout.dateRect.midX, format.size.width / 2, accuracy: 0.001, context)
                XCTAssertGreaterThan(layout.dateRect.minY, format.size.height * 0.85, context)
            }
        }
    }

    func testRendererHasOnePagePerPhoto() {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 3)).image { _ in }
        let pages = (0..<3).map { PrintPage(id: "\($0)", image: image, dateText: nil) }
        XCTAssertEqual(PrintPageRenderer(pages: pages).numberOfPages, 3)
    }

    func testPhotoKeepsAspectRatio() {
        let layout = PrintLayout(pageSize: page, photoSize: CGSize(width: 4000, height: 3000))
        XCTAssertEqual(layout.photoRect.width / layout.photoRect.height, 4.0 / 3.0, accuracy: 0.001)
    }

    func testDateIsCenteredAtBottom() {
        let layout = PrintLayout(pageSize: page, photoSize: CGSize(width: 3000, height: 4000))
        XCTAssertEqual(layout.dateRect.midX, page.width / 2, accuracy: 0.001)
        XCTAssertGreaterThan(layout.dateRect.minY, page.height * 0.85)
        XCTAssertTrue(layout.pageRect.contains(layout.dateRect))
    }

    func testPhotoIsCenteredHorizontally() {
        let layout = PrintLayout(pageSize: page, photoSize: CGSize(width: 4000, height: 3000))
        XCTAssertEqual(layout.photoRect.midX, page.width / 2, accuracy: 0.001)
    }

    func testEmptyPhotoFallsBackToArea() {
        let area = CGRect(x: 1, y: 2, width: 10, height: 20)
        XCTAssertEqual(PrintLayout.fit(.zero, in: area), area)
    }
}
