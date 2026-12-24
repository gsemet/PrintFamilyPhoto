import ImageIO
import UniformTypeIdentifiers
import UIKit
import XCTest
@testable import PrintFamilyPhoto

final class StagedPhotoTests: XCTestCase {
    private func jpeg(_ size: CGSize, orientation: Int = 1, exifDate: String? = nil) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: size.width / 3, height: size.height / 2))
        }
        let data = NSMutableData()
        let type = UTType.jpeg.identifier as CFString
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, type, 1, nil))
        var properties: [CFString: Any] = [kCGImagePropertyOrientation: orientation]
        if let exifDate {
            properties[kCGImagePropertyExifDictionary] = [kCGImagePropertyExifDateTimeOriginal: exifDate]
        }
        CGImageDestinationAddImage(destination, try XCTUnwrap(image.cgImage), properties as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func staged(_ data: Data, maxPixelSize: Int) throws -> StagedPhoto? {
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        return StagedPhoto(data: data, source: source, maxPixelSize: maxPixelSize)
    }

    /// The paper is chosen from the size known before decoding.
    func testSizeKnownBeforeDecodingIsWithinAPixel() throws {
        for side in stride(from: 301, through: 799, by: 17) {
            for orientation in [1, 6] {
                let data = try jpeg(CGSize(width: 800, height: side), orientation: orientation)
                let photo = try XCTUnwrap(try staged(data, maxPixelSize: 240))
                let size = try XCTUnwrap(photo.image()?.size)
                XCTAssertEqual(size.width, photo.pixelSize.width, accuracy: 1, "800x\(side), \(orientation)")
                XCTAssertEqual(size.height, photo.pixelSize.height, accuracy: 1, "800x\(side), \(orientation)")
            }
        }
    }

    /// One pixel would turn the paper of an almost square photo.
    func testAlmostSquarePhotoKeepsItsDecodedOrientation() throws {
        for side in 796...804 {
            let photo = try XCTUnwrap(try staged(try jpeg(CGSize(width: 800, height: side)), maxPixelSize: 240))
            XCTAssertEqual(photo.image()?.size, photo.pixelSize, "800x\(side)")
        }
    }

    func testStagedPageRendersTheSamePixelsAsADecodedOne() throws {
        try assertSamePixels(CGSize(width: 901, height: 603))
        // ImageIO does not round the reduced height of this one like `clampedSize`.
        let rounded = CGSize(width: 8000, height: 3345)
        let photo = try XCTUnwrap(try staged(try jpeg(rounded), maxPixelSize: 2400))
        XCTAssertNotEqual(photo.image()?.size, photo.pixelSize)
        try assertSamePixels(rounded)
    }

    private func assertSamePixels(_ size: CGSize) throws {
        let data = try jpeg(size, exifDate: "2025:12:19 11:40:00")
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try XCTUnwrap(ImageMetadata.decodeThumbnail(from: source, maxPixelSize: 2400))
        let lazy = try XCTUnwrap(PrintPage.make(id: "a", original: data, creation: nil))
        let decoded = PrintPage(id: "b", image: image, date: ImageMetadata.captureDate(from: source))
        guard case .staged = lazy.source else { return XCTFail("Expected a staged page") }
        XCTAssertEqual(lazy.dateText, decoded.dateText)
        for scale in [1.0, 2.0] {
            let renders = [lazy, decoded].map {
                PrintPageDrawer.renderImage(page: $0, pageSize: CGSize(width: 288, height: 432), scale: scale)
                    .cgImage?.dataProvider?.data as Data?
            }
            XCTAssertNotNil(renders[0])
            XCTAssertEqual(renders[0], renders[1])
        }
    }

    func testFileIsRemovedWithThePhoto() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pfp-print")
        let data = try jpeg(CGSize(width: 40, height: 30))
        var photo = try staged(data, maxPixelSize: 240)
        XCTAssertNotNil(photo?.image())
        let during = try FileManager.default.contentsOfDirectory(atPath: folder.path).count
        photo = nil
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, during - 1)
    }

    func testLeftoversAreDeleted() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        for _ in 0..<2 {
            XCTAssertEqual(StagedPhoto.emptiedDirectory(at: folder), folder)
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
            try Data([1]).write(to: folder.appendingPathComponent("left"))
        }
    }

    func testRemovingLeftoversSparesAnOpenPreview() throws {
        let page = try XCTUnwrap(PrintPage.make(id: "a", original: try jpeg(CGSize(width: 40, height: 30)),
                                                creation: nil))
        StagedPhoto.removeLeftovers()
        XCTAssertNotNil(page.loadImage())
    }

    func testUnreadableDataGivesNoPage() {
        XCTAssertNil(PrintPage.make(id: "x", original: Data("not an image".utf8), creation: nil))
    }

    @MainActor
    func testPreparingNeighboursAcceptsTheEndsOfTheBatch() async throws {
        let page = try XCTUnwrap(PrintPage.make(id: "a", original: try jpeg(CGSize(width: 40, height: 30)),
                                                creation: nil))
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "StagedPhotoTests"))
        let model = PrintPreviewModel(defaults: defaults) { [page, page] }
        await model.prepareNeighbours(of: 0)
        await model.load()
        for index in 0...2 { await model.prepareNeighbours(of: index) }
        XCTAssertEqual(model.pages.count, 2)
    }
}
