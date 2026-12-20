import Foundation
import UIKit
import XCTest
@testable import PrintFamilyPhoto

final class DateStampSettingsTests: XCTestCase {
    private let utc = TimeZone(secondsFromGMT: 0) ?? .current
    private let sampleDate = Date(timeIntervalSince1970: 1_766_144_400) // 2025-12-19 11:40 UTC

    func testDefaultsAreBottomCenterLongWithoutTime() throws {
        let suite = "DateStampSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let loaded = DateStampSettings.load(from: defaults)
        XCTAssertEqual(loaded.verticalPosition, .bottom)
        XCTAssertEqual(loaded.horizontalAlignment, .center)
        XCTAssertEqual(loaded.dateFormat, .long)
        XCTAssertFalse(loaded.includeTime)
        XCTAssertEqual(loaded.style, .whiteShadow)
        XCTAssertEqual(loaded.style.number, 1)
    }

    func testSettingsPersistAcrossLoads() throws {
        let suite = "DateStampSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let custom = DateStampSettings(
            verticalPosition: .top,
            horizontalAlignment: .leading,
            dateFormat: .iso,
            includeTime: true,
            style: .frostedPill
        )
        custom.save(to: defaults)

        XCTAssertEqual(DateStampSettings.load(from: defaults), custom)
    }

    func testStyleCyclesFromOneToSixAndWraps() {
        var style = DateRenderStyle.whiteShadow
        let numbers = (0..<7).map { _ -> Int in
            let current = style.number
            style = style.next
            return current
        }
        XCTAssertEqual(numbers, [1, 2, 3, 4, 5, 6, 1])
    }

    func testAllSixStylesRenderWithoutError() {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 150), format: format).image { ctx in
            UIColor.darkGray.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 200, height: 150))
        }
        let page = PrintPage(
            id: "s",
            image: photo,
            date: sampleDate,
            locale: Locale(identifier: "fr_FR"),
            timeZone: utc
        )
        for style in DateRenderStyle.allCases {
            let settings = DateStampSettings(style: style)
            let rendered = PrintPageDrawer.renderImage(page: page, pageSize: CGSize(width: 432, height: 288),
                                                       settings: settings, scale: 1)
            XCTAssertNotNil(rendered.cgImage)
        }
    }

    func testPaperFormatPersistsAcrossLoads() throws {
        let suite = "DateStampSettingsTests.paper.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertEqual(PaperFormat.loadDefault(from: defaults), .tenByFifteen)
        PaperFormat.a4Paper.saveAsDefault(to: defaults)
        XCTAssertEqual(PaperFormat.loadDefault(from: defaults), .a4Paper)
    }

    func testIsoAndTimeFormatting() {
        let iso = PrintDate.text(
            date: sampleDate,
            format: .iso,
            includeTime: false,
            locale: Locale(identifier: "fr_FR"),
            timeZone: utc
        )
        XCTAssertEqual(iso, "2025/12/19")

        let isoTime = PrintDate.text(
            date: sampleDate,
            format: .iso,
            includeTime: true,
            locale: Locale(identifier: "fr_FR"),
            timeZone: utc
        )
        XCTAssertEqual(isoTime, "2025/12/19 11:40")

        let longTime = PrintDate.text(
            date: sampleDate,
            format: .long,
            includeTime: true,
            locale: Locale(identifier: "fr_FR"),
            timeZone: utc
        )
        XCTAssertEqual(longTime?.contains("19 décembre 2025"), true)
        XCTAssertEqual(longTime?.contains("11:40"), true)

        let shortFr = PrintDate.text(
            date: sampleDate,
            format: .short,
            includeTime: false,
            locale: Locale(identifier: "fr_FR"),
            timeZone: utc
        )
        XCTAssertEqual(shortFr, "19/12/2025")

        let shortFrTime = PrintDate.text(
            date: sampleDate,
            format: .short,
            includeTime: true,
            locale: Locale(identifier: "fr_FR"),
            timeZone: utc
        )
        XCTAssertEqual(shortFrTime?.contains("19/12/2025"), true)
        XCTAssertEqual(shortFrTime?.contains("11:40"), true)
    }

    func testDateFormatCyclesLongShortIso() {
        XCTAssertEqual(DateDisplayFormat.long.next, .short)
        XCTAssertEqual(DateDisplayFormat.short.next, .iso)
        XCTAssertEqual(DateDisplayFormat.iso.next, .long)
    }

    func testCorruptUserDefaultsFallBackToDefaults() throws {
        let suite = "DateStampSettingsTests.corrupt.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set("invalid", forKey: "pfp.date.verticalPosition")
        defaults.set("invalid", forKey: "pfp.date.horizontalAlignment")
        defaults.set("invalid", forKey: "pfp.date.format")
        defaults.set("invalid", forKey: "pfp.date.style")
        defaults.set("not-a-paper", forKey: "pfp.paper.format")

        XCTAssertEqual(DateStampSettings.load(from: defaults), DateStampSettings())
        XCTAssertEqual(PaperFormat.loadDefault(from: defaults), .tenByFifteen)
    }

    func testTopPlacementMovesDateRectNearTop() {
        let page = CGSize(width: 288, height: 432)
        let topSettings = DateStampSettings(verticalPosition: .top, horizontalAlignment: .leading)
        let layout = PrintLayout(pageSize: page, photoSize: CGSize(width: 3000, height: 4000), settings: topSettings)
        XCTAssertLessThan(layout.dateRect.maxY, page.height * 0.15)
        XCTAssertEqual(layout.dateAlignment, .leading)
    }
}
