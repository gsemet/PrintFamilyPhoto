import ImageIO
import UniformTypeIdentifiers
import UIKit
import XCTest
@testable import PrintFamilyPhoto

final class SharedPhotoLoaderTests: XCTestCase {
    private let utc = TimeZone(secondsFromGMT: 0) ?? .current
    private let english = Locale(identifier: "en_GB")
    private var folder = URL(fileURLWithPath: NSTemporaryDirectory())

    override func setUpWithError() throws {
        folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// Writes a small JPEG, with an EXIF capture date when `exifDate` is given.
    private func writePhoto(named name: String, exifDate: String?, creation: Date?,
                            size: CGSize = CGSize(width: 40, height: 30), orientation: Int? = nil) throws -> URL {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let image = renderer.image { context in
            UIColor.red.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        let data = NSMutableData()
        let type = UTType.jpeg.identifier as CFString
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, type, 1, nil))
        var properties: [CFString: Any] = [:]
        if let exifDate {
            properties[kCGImagePropertyExifDictionary] = [kCGImagePropertyExifDateTimeOriginal: exifDate]
        }
        if let orientation { properties[kCGImagePropertyOrientation] = orientation }
        CGImageDestinationAddImage(destination, try XCTUnwrap(image.cgImage), properties as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let url = folder.appendingPathComponent(name)
        try (data as Data).write(to: url)
        if let creation {
            try FileManager.default.setAttributes([.creationDate: creation], ofItemAtPath: url.path)
        }
        return url
    }

    func testExifDateWinsOverFileCreationDate() throws {
        let url = try writePhoto(named: "a.jpg", exifDate: "2025:12:19 11:40:00",
                                 creation: Date(timeIntervalSince1970: 1_700_000_000))
        let page = try XCTUnwrap(SharedPhotoLoader.page(fileURL: url, locale: english, timeZone: utc))
        XCTAssertEqual(page.dateText, "19 December 2025")
    }

    func testFileCreationDateIsFallback() throws {
        let url = try writePhoto(named: "b.jpg", exifDate: nil, creation: Date(timeIntervalSince1970: 1_700_000_000))
        let page = try XCTUnwrap(SharedPhotoLoader.page(fileURL: url, locale: english, timeZone: utc))
        XCTAssertEqual(page.dateText, "14 November 2023")
    }

    func testPageImageIsLoaded() throws {
        let url = try writePhoto(named: "c.jpg", exifDate: nil, creation: nil)
        let page = try XCTUnwrap(SharedPhotoLoader.page(fileURL: url, locale: english, timeZone: utc))
        XCTAssertEqual(page.image.size.width * page.image.scale, 40, accuracy: 1)
    }

    func testOversizeImageComesOutAtTheLimit() throws {
        let url = try writePhoto(named: "big.jpg", exifDate: nil, creation: nil,
                                 size: CGSize(width: 3000, height: 1500))
        let page = try XCTUnwrap(SharedPhotoLoader.page(fileURL: url, locale: english, timeZone: utc))
        XCTAssertEqual(page.image.size.width * page.image.scale, 2400, accuracy: 1)
        XCTAssertEqual(page.image.size.height * page.image.scale, 1200, accuracy: 1)
    }

    func testOrientationIsKeptWhenDownsampling() throws {
        // Stored landscape, EXIF orientation 6 (rotate 90 degrees): displayed portrait.
        let url = try writePhoto(named: "turned.jpg", exifDate: nil, creation: nil,
                                 size: CGSize(width: 3000, height: 1500), orientation: 6)
        let page = try XCTUnwrap(SharedPhotoLoader.page(fileURL: url, locale: english, timeZone: utc))
        XCTAssertEqual(page.image.size.width * page.image.scale, 1200, accuracy: 1)
        XCTAssertEqual(page.image.size.height * page.image.scale, 2400, accuracy: 1)
    }

    func testSmallImageIsNotEnlarged() throws {
        let url = try writePhoto(named: "small.jpg", exifDate: nil, creation: nil)
        let page = try XCTUnwrap(SharedPhotoLoader.page(fileURL: url, locale: english, timeZone: utc))
        XCTAssertEqual(page.image.size.width * page.image.scale, 40, accuracy: 1)
    }

    func testNotAnImageGivesNoPage() throws {
        let url = folder.appendingPathComponent("note.jpg")
        try Data("not an image".utf8).write(to: url)
        XCTAssertNil(SharedPhotoLoader.page(fileURL: url, locale: english, timeZone: utc))
    }

    func testMissingFileGivesNoPage() {
        XCTAssertNil(SharedPhotoLoader.page(fileURL: folder.appendingPathComponent("none.jpg")))
    }

    func testProvidersGiveOnePagePerImageInOrder() async throws {
        let first = try writePhoto(named: "1.jpg", exifDate: "2025:12:19 11:40:00", creation: nil)
        let second = try writePhoto(named: "2.jpg", exifDate: "2024:01:02 10:00:00", creation: nil)
        let providers = try [first, second].map { try XCTUnwrap(NSItemProvider(contentsOf: $0)) }
        let staging = SharedPhotoLoader.makeStagingDirectory()
        defer { SharedPhotoLoader.removeStagingDirectory(staging) }
        let pages = await SharedPhotoLoader.pages(from: providers, stagingDirectory: staging, locale: english)
        XCTAssertEqual(pages.count, 2)
        XCTAssertEqual(pages.map(\.dateText), ["19 December 2025", "2 January 2024"].map { Optional($0) })
    }

    func testSharedPagesAreDiskBackedAndCleanedUpWithStaging() async throws {
        let photo = try writePhoto(
            named: "batch.jpg",
            exifDate: "2025:12:19 11:40:00",
            creation: nil,
            size: CGSize(width: 200, height: 100),
            orientation: 6
        )
        let provider = try XCTUnwrap(NSItemProvider(contentsOf: photo))
        let staging = SharedPhotoLoader.makeStagingDirectory()
        let pages = await SharedPhotoLoader.pages(from: [provider], stagingDirectory: staging, locale: english)
        let page = try XCTUnwrap(pages.first)
        XCTAssertEqual(page.imageSize, CGSize(width: 100, height: 200))
        if case .file(let stagedURL, _, _) = page.source {
            XCTAssertTrue(FileManager.default.fileExists(atPath: stagedURL.path))
        } else {
            XCTFail("Expected disk-backed lazy image source for shared photo")
        }
        SharedPhotoLoader.removeStagingDirectory(staging)
        XCTAssertFalse(FileManager.default.fileExists(atPath: staging.path))
    }

    func testNonImageProvidersAreSkipped() async {
        let provider = NSItemProvider(item: "text" as NSString, typeIdentifier: UTType.plainText.identifier)
        let pages = await SharedPhotoLoader.pages(from: [provider], locale: english)
        XCTAssertTrue(pages.isEmpty)
    }

    func testPreviewModelLoadsPagesFromLoader() async {
        let model = await PrintPreviewModel { [] }
        await model.load()
        let (loading, count) = await (model.isLoading, model.pages.count)
        XCTAssertFalse(loading)
        XCTAssertEqual(count, 0)
    }
}
