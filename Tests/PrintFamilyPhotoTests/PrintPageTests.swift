import ImageIO
import UniformTypeIdentifiers
import UIKit
import XCTest
@testable import PrintFamilyPhoto

final class PrintPageTests: XCTestCase {
    private let utc = TimeZone(secondsFromGMT: 0) ?? .current
    private let english = Locale(identifier: "en_GB")
    private let creation = Date(timeIntervalSince1970: 1_700_000_000) // 14 November 2023

    private func jpeg(exifDate: String?) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 10), format: format).image { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 20, height: 10))
        }
        let data = NSMutableData()
        let type = UTType.jpeg.identifier as CFString
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, type, 1, nil))
        var properties: [CFString: Any] = [:]
        if let exifDate {
            properties[kCGImagePropertyExifDictionary] = [kCGImagePropertyExifDateTimeOriginal: exifDate]
        }
        CGImageDestinationAddImage(destination, try XCTUnwrap(image.cgImage), properties as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    func testMakeKeepsIdAndImage() throws {
        let page = try XCTUnwrap(PrintPage.make(id: "p1", data: jpeg(exifDate: nil), creation: nil,
                                                locale: english, timeZone: utc))
        XCTAssertEqual(page.id, "p1")
        XCTAssertEqual(page.image.size.width * page.image.scale, 20, accuracy: 1)
    }

    func testMakeUsesExifDateOverCreation() throws {
        let page = try XCTUnwrap(PrintPage.make(id: "p", data: jpeg(exifDate: "2025:12:19 11:40:00"),
                                                creation: creation, locale: english, timeZone: utc))
        XCTAssertEqual(page.dateText, "19 December 2025")
    }

    func testMakeFallsBackToCreationDate() throws {
        let page = try XCTUnwrap(PrintPage.make(id: "p", data: jpeg(exifDate: nil), creation: creation,
                                                locale: english, timeZone: utc))
        XCTAssertEqual(page.dateText, "14 November 2023")
    }

    func testMakeWithoutAnyDateHasNoText() throws {
        let page = try XCTUnwrap(PrintPage.make(id: "p", data: jpeg(exifDate: nil), creation: nil,
                                                locale: english, timeZone: utc))
        XCTAssertNil(page.dateText)
    }

    func testMakeFromBadDataGivesNoPage() {
        XCTAssertNil(PrintPage.make(id: "p", data: Data("nope".utf8), creation: creation))
    }

    func testMakeFromDecodedImageUsesGivenDates() {
        let page = PrintPage.make(id: "q", image: UIImage(), captureDate: nil, creation: creation,
                                  locale: english, timeZone: utc)
        XCTAssertEqual(page.dateText, "14 November 2023")
    }
}
