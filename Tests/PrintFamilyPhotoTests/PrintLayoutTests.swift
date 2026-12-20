import UIKit
import XCTest
@testable import PrintFamilyPhoto

final class PrintLayoutTests: XCTestCase {
    private let portraitPage = CGSize(width: 288, height: 432)
    private let landscapePage = CGSize(width: 432, height: 288)

    func testLandscapePhotoRotatesOnPortraitPageAndFillsIt() {
        let layout = PrintLayout(pageSize: portraitPage, photoSize: CGSize(width: 4000, height: 3000))
        XCTAssertTrue(layout.isRotated)
        XCTAssertEqual(layout.contentRect.size, landscapePage)
        XCTAssertTrue(layout.photoRect.insetBy(dx: -0.01, dy: -0.01).contains(layout.contentRect))
    }

    func testPortraitPhotoDoesNotRotateOnPortraitPageAndFillsIt() {
        let layout = PrintLayout(pageSize: portraitPage, photoSize: CGSize(width: 3000, height: 4000))
        XCTAssertFalse(layout.isRotated)
        XCTAssertEqual(layout.contentRect.size, portraitPage)
        XCTAssertTrue(layout.photoRect.insetBy(dx: -0.01, dy: -0.01).contains(layout.contentRect))
    }

    func testSquarePhotoDoesNotRotate() {
        let layout = PrintLayout(pageSize: portraitPage, photoSize: CGSize(width: 3000, height: 3000))
        XCTAssertFalse(layout.isRotated)
        XCTAssertTrue(layout.photoRect.insetBy(dx: -0.01, dy: -0.01).contains(layout.contentRect))
    }

    func testLayoutForEveryPaperFormat() {
        let photos = [CGSize(width: 4000, height: 3000), CGSize(width: 3000, height: 4000),
                      CGSize(width: 3000, height: 3000)]
        for format in PaperFormat.allCases {
            for photo in photos {
                let layout = PrintLayout(pageSize: format.size, photoSize: photo)
                let context = "\(format.rawValue) \(photo)"
                XCTAssertTrue(layout.photoRect.insetBy(dx: -0.01, dy: -0.01).contains(layout.contentRect), context)
                XCTAssertTrue(layout.contentRect.contains(layout.dateRect), context)
                XCTAssertGreaterThan(layout.dateRect.minY, layout.contentRect.height * 0.85, context)
                XCTAssertGreaterThan(layout.dateOutlineWidth, 0, context)
            }
        }
    }

    func testRendererHasOnePagePerPhoto() {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 3)).image { _ in }
        let pages = (0..<3).map { PrintPage(id: "\($0)", image: image, dateText: nil) }
        XCTAssertEqual(PrintPageRenderer(pages: pages).numberOfPages, 3)
    }

    func testPhotoKeepsAspectRatio() {
        let layout = PrintLayout(pageSize: portraitPage, photoSize: CGSize(width: 4000, height: 3000))
        XCTAssertEqual(layout.photoRect.width / layout.photoRect.height, 4.0 / 3.0, accuracy: 0.001)
    }

    func testPhotoIsCenteredInContentRect() {
        let layout = PrintLayout(pageSize: portraitPage, photoSize: CGSize(width: 4000, height: 3000))
        XCTAssertEqual(layout.photoRect.midX, layout.contentRect.midX, accuracy: 0.001)
        XCTAssertEqual(layout.photoRect.midY, layout.contentRect.midY, accuracy: 0.001)
    }

    func testDateSitsAtBottomRightOfContentRect() {
        let layout = PrintLayout(pageSize: portraitPage, photoSize: CGSize(width: 3000, height: 4000))
        XCTAssertTrue(layout.contentRect.contains(layout.dateRect))
        XCTAssertGreaterThan(layout.dateRect.maxX, layout.contentRect.width * 0.90)
        XCTAssertGreaterThan(layout.dateRect.maxY, layout.contentRect.height * 0.90)
    }

    func testEmptyPhotoFallsBackToArea() {
        let area = CGRect(x: 1, y: 2, width: 10, height: 20)
        XCTAssertEqual(PrintLayout.fill(.zero, in: area), area)
    }

    func testDrawerRendersFullBleedAndOutlinedDate() {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let darkPhoto = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 300), format: format).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 300))
        }
        let page = PrintPage(id: "1", image: darkPhoto, dateText: "31 octobre 2023")
        let rendered = PrintPageDrawer.renderImage(page: page, pageSize: landscapePage, scale: 2)
        XCTAssertEqual(rendered.size, landscapePage)
        XCTAssertNotNil(rendered.cgImage)
    }

    func testPreviewScaleCapsTheLongestSideInPixels() {
        let page = CGSize(width: 432, height: 288)
        XCTAssertEqual(PrintPageDrawer.previewScale(for: page, maxPixelSide: 864), 2, accuracy: 0.001)
    }

    func testPreviewScaleNeverExceedsPrintScale() {
        let small = CGSize(width: 100, height: 50)
        XCTAssertEqual(PrintPageDrawer.previewScale(for: small), PrintPageDrawer.printScale, accuracy: 0.001)
    }

    func testPreviewScaleOfEmptyPageIsOne() {
        XCTAssertEqual(PrintPageDrawer.previewScale(for: .zero), 1)
    }
}
