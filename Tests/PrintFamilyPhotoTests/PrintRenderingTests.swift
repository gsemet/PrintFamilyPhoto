import ImageIO
import UIKit
import UniformTypeIdentifiers
import XCTest
@testable import PrintFamilyPhoto

final class PrintRenderingTests: XCTestCase {
    private let utc = TimeZone(secondsFromGMT: 0) ?? .current
    private let sampleDate = Date(timeIntervalSince1970: 1_766_144_400) // 2025-12-19 11:40 UTC

    private func solidImage(size: CGSize, color: UIColor) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            color.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
        }
    }

    private struct RGBPixel {
        let red: UInt8
        let green: UInt8
        let blue: UInt8
    }

    private func pixelRGB(_ image: UIImage, at normalizedPoint: CGPoint) throws -> RGBPixel {
        let cgImage = try XCTUnwrap(image.cgImage)
        let pixelX = min(cgImage.width - 1, max(0, Int(CGFloat(cgImage.width) * normalizedPoint.x)))
        let pixelY = min(cgImage.height - 1, max(0, Int(CGFloat(cgImage.height) * normalizedPoint.y)))
        var pixel = [UInt8](repeating: 0, count: 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let ctx = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8,
            bytesPerRow: 4, space: colorSpace, bitmapInfo: bitmapInfo
        ) else {
            XCTFail("Could not create 1x1 pixel sampling context")
            return RGBPixel(red: 0, green: 0, blue: 0)
        }
        let drawOriginY = -(cgImage.height - 1 - pixelY)
        ctx.draw(cgImage, in: CGRect(x: -pixelX, y: drawOriginY, width: cgImage.width, height: cgImage.height))
        return RGBPixel(red: pixel[0], green: pixel[1], blue: pixel[2])
    }

    private func hasNonUniformPixels(_ image: UIImage, in normalizedRect: CGRect, baseline: UInt8) throws -> Bool {
        let cgImage = try XCTUnwrap(image.cgImage)
        let originX = Int(CGFloat(cgImage.width) * normalizedRect.minX)
        let originY = Int(CGFloat(cgImage.height) * normalizedRect.minY)
        let width = max(1, Int(CGFloat(cgImage.width) * normalizedRect.width))
        let height = max(1, Int(CGFloat(cgImage.height) * normalizedRect.height))
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &bytes, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return false }
        ctx.draw(cgImage, in: CGRect(x: -originX, y: -(cgImage.height - originY - height),
                                     width: cgImage.width, height: cgImage.height))
        for offset in stride(from: 0, to: bytes.count, by: 4) {
            let diff = abs(Int(bytes[offset]) - Int(baseline))
                + abs(Int(bytes[offset + 1]) - Int(baseline))
                + abs(Int(bytes[offset + 2]) - Int(baseline))
            if diff > 90 { return true }
        }
        return false
    }

    func testLandscapePhotoActuallyRotatesPixels90DegreesOnPortraitPage() throws {
        // Landscape photo: top half pure red, bottom half pure blue.
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 266), format: format).image { ctx in
            UIColor.red.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 133))
            UIColor.blue.setFill()
            ctx.fill(CGRect(x: 0, y: 133, width: 400, height: 133))
        }
        let page = PrintPage(id: "rot", image: photo, date: nil)
        let rendered = PrintPageDrawer.renderImage(page: page, pageSize: CGSize(width: 288, height: 432), scale: 1)

        // Rotated 90° clockwise: top (red) moves to the right side, bottom (blue) moves to the left side.
        let right = try pixelRGB(rendered, at: CGPoint(x: 0.75, y: 0.50))
        let left = try pixelRGB(rendered, at: CGPoint(x: 0.25, y: 0.50))
        XCTAssertGreaterThan(right.red, 200)
        XCTAssertLessThan(right.blue, 40)
        XCTAssertGreaterThan(left.blue, 200)
        XCTAssertLessThan(left.red, 40)
    }

    func testWhiteStripStyleDrawsPureWhiteBandAtBottomAndTop() throws {
        let darkPhoto = solidImage(size: CGSize(width: 300, height: 450), color: .black)
        let page = PrintPage(id: "strip", image: darkPhoto, date: sampleDate,
                             locale: Locale(identifier: "en_US"), timeZone: utc)
        let pageSize = CGSize(width: 288, height: 432)

        let bottomSettings = DateStampSettings(verticalPosition: .bottom, style: .whiteStrip)
        let bottomRendered = PrintPageDrawer.renderImage(page: page, pageSize: pageSize,
                                                         settings: bottomSettings, scale: 1)
        let bottomCorner = try pixelRGB(bottomRendered, at: CGPoint(x: 0.05, y: 0.96))
        let topMiddle = try pixelRGB(bottomRendered, at: CGPoint(x: 0.50, y: 0.20))
        XCTAssertGreaterThan(bottomCorner.red, 245)
        XCTAssertGreaterThan(bottomCorner.green, 245)
        XCTAssertGreaterThan(bottomCorner.blue, 245)
        XCTAssertLessThan(topMiddle.red, 10)

        let topSettings = DateStampSettings(verticalPosition: .top, style: .whiteStrip)
        let topRendered = PrintPageDrawer.renderImage(page: page, pageSize: pageSize, settings: topSettings, scale: 1)
        let topCorner = try pixelRGB(topRendered, at: CGPoint(x: 0.05, y: 0.04))
        XCTAssertGreaterThan(topCorner.red, 245)
    }

    func testDateRendersInRequestedCornerAndVisibleOnDarkAndLightPhotos() throws {
        let darkPhoto = solidImage(size: CGSize(width: 300, height: 450), color: .black)
        let lightPhoto = solidImage(size: CGSize(width: 300, height: 450), color: .white)
        let pageSize = CGSize(width: 288, height: 432)
        let topBand = CGRect(x: 0.02, y: 0.02, width: 0.96, height: 0.14)
        let bottomBand = CGRect(x: 0.02, y: 0.84, width: 0.96, height: 0.14)

        let topPage = PrintPage(id: "t", image: darkPhoto, date: sampleDate,
                                locale: Locale(identifier: "fr_FR"), timeZone: utc)
        let topRendered = PrintPageDrawer.renderImage(
            page: topPage,
            pageSize: pageSize,
            settings: DateStampSettings(verticalPosition: .top, horizontalAlignment: .leading, style: .whiteShadow),
            scale: 2
        )
        XCTAssertTrue(try hasNonUniformPixels(topRendered, in: topBand, baseline: 0))
        XCTAssertFalse(try hasNonUniformPixels(topRendered, in: bottomBand, baseline: 0))

        for style in DateRenderStyle.allCases {
            let settings = DateStampSettings(verticalPosition: .bottom, horizontalAlignment: .center, style: style)
            let darkRendered = PrintPageDrawer.renderImage(
                page: PrintPage(id: "d", image: darkPhoto, date: sampleDate,
                                locale: Locale(identifier: "fr_FR"), timeZone: utc),
                pageSize: pageSize, settings: settings, scale: 2
            )
            XCTAssertTrue(try hasNonUniformPixels(darkRendered, in: bottomBand, baseline: 0),
                          "Style \(style.rawValue) not visible on dark background")

            let lightRendered = PrintPageDrawer.renderImage(
                page: PrintPage(id: "l", image: lightPhoto, date: sampleDate,
                                locale: Locale(identifier: "fr_FR"), timeZone: utc),
                pageSize: pageSize, settings: settings, scale: 2
            )
            XCTAssertTrue(try hasNonUniformPixels(lightRendered, in: bottomBand, baseline: 255),
                          "Style \(style.rawValue) not visible on light background")
        }
    }

    func testHorizontalAlignmentPlacesDateInLeftCenterOrRightThird() throws {
        let darkPhoto = solidImage(size: CGSize(width: 450, height: 300), color: .black)
        let pageSize = CGSize(width: 432, height: 288)
        let page = PrintPage(id: "align", image: darkPhoto, date: sampleDate,
                             locale: Locale(identifier: "en_US"), timeZone: utc)
        let leftBand = CGRect(x: 0.02, y: 0.84, width: 0.22, height: 0.14)
        let rightBand = CGRect(x: 0.76, y: 0.84, width: 0.22, height: 0.14)

        let leftRendered = PrintPageDrawer.renderImage(
            page: page, pageSize: pageSize,
            settings: DateStampSettings(horizontalAlignment: .leading, dateFormat: .iso, style: .whiteShadow),
            scale: 2
        )
        XCTAssertTrue(try hasNonUniformPixels(leftRendered, in: leftBand, baseline: 0))
        XCTAssertFalse(try hasNonUniformPixels(leftRendered, in: rightBand, baseline: 0))

        let rightRendered = PrintPageDrawer.renderImage(
            page: page, pageSize: pageSize,
            settings: DateStampSettings(horizontalAlignment: .trailing, dateFormat: .iso, style: .whiteShadow),
            scale: 2
        )
        XCTAssertTrue(try hasNonUniformPixels(rightRendered, in: rightBand, baseline: 0))
        XCTAssertFalse(try hasNonUniformPixels(rightRendered, in: leftBand, baseline: 0))
    }

    func testLongLocalizedDateWithTimeAndRotatedPhotoRenderCleanly() throws {
        let darkLandscape = solidImage(size: CGSize(width: 450, height: 300), color: .black)
        let arabicPage = PrintPage(id: "ar", image: darkLandscape, date: sampleDate,
                                   locale: Locale(identifier: "ar_SA"), timeZone: utc)
        let rendered = PrintPageDrawer.renderImage(
            page: arabicPage,
            pageSize: CGSize(width: 288, height: 432),
            settings: DateStampSettings(dateFormat: .long, includeTime: true, style: .frostedPill),
            scale: 2
        )
        // Rotated 90° clockwise onto portrait paper: the photo's bottom edge sits on the left side of the page.
        let leftEdgeBand = CGRect(x: 0.01, y: 0.05, width: 0.20, height: 0.90)
        XCTAssertTrue(try hasNonUniformPixels(rendered, in: leftEdgeBand, baseline: 0))
    }

    func testShareExtensionDownsamplingRetainsTen12MPImagesWithinBudget() throws {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let sampleURL = folder.appendingPathComponent("12mp.jpg")
        try autoreleasepool {
            let big = solidImage(size: CGSize(width: 4000, height: 3000), color: .darkGray)
            let data = NSMutableData()
            let dest = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(dest, try XCTUnwrap(big.cgImage), nil)
            XCTAssertTrue(CGImageDestinationFinalize(dest))
            try (data as Data).write(to: sampleURL)
        }

        let batchLimit = SharedPhotoLoader.targetPixelSize(forCount: 10)
        XCTAssertEqual(batchLimit, 1600)

        // Retain all 10 pages simultaneously (matching real Share Extension state).
        var retained: [PrintPage] = []
        retained.reserveCapacity(10)
        for _ in 0..<10 {
            let page = try XCTUnwrap(SharedPhotoLoader.page(
                fileURL: sampleURL,
                maxPixelSize: batchLimit,
                locale: Locale(identifier: "en_US"),
                timeZone: utc
            ))
            let maxDecodedSide = max(page.image.size.width * page.image.scale,
                                     page.image.size.height * page.image.scale)
            XCTAssertLessThanOrEqual(maxDecodedSide, CGFloat(batchLimit) + 1)
            retained.append(page)
        }
        XCTAssertEqual(retained.count, 10)

        let pageSize = PaperFormat.a4Paper.size(for: retained[0].image.size)
        let preview = PrintPageDrawer.renderImage(page: retained[0], pageSize: pageSize,
                                                  scale: PrintPageDrawer.previewScale(for: pageSize))
        XCTAssertLessThanOrEqual(max(preview.size.width * preview.scale, preview.size.height * preview.scale), 1602)
    }
}
