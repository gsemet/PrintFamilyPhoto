import XCTest
@testable import PrintFamilyPhoto

private struct FakeReader: CaptureDateReading {
    let date: Date?
    func captureDate() async -> Date? { date }
}

final class PrintDateTests: XCTestCase {
    private let utc = TimeZone(secondsFromGMT: 0) ?? .current
    private let capture = Date(timeIntervalSince1970: 1_766_144_400) // 2025-12-19 11:40 UTC
    private let creation = Date(timeIntervalSince1970: 1_700_000_000) // 2023-11-14 22:13 UTC

    func testCaptureDateWinsOverCreation() {
        XCTAssertEqual(PrintDate.chosen(capture: capture, creation: creation), capture)
    }

    func testCreationIsFallback() {
        XCTAssertEqual(PrintDate.chosen(capture: nil, creation: creation), creation)
    }

    func testNoDate() {
        XCTAssertNil(PrintDate.text(capture: nil, creation: nil, locale: Locale(identifier: "en_GB")))
    }

    func testLongDateInBritishEnglish() {
        let text = PrintDate.text(capture: capture, creation: nil, locale: Locale(identifier: "en_GB"), timeZone: utc)
        XCTAssertEqual(text, "19 December 2025")
    }

    func testLongDateInFrench() {
        let text = PrintDate.text(capture: capture, creation: nil, locale: Locale(identifier: "fr_FR"), timeZone: utc)
        XCTAssertEqual(text, "19 décembre 2025")
        let oct = Date(timeIntervalSince1970: 1_698_753_600) // 2023-10-31 12:00 UTC
        let octText = PrintDate.text(capture: oct, creation: nil, locale: Locale(identifier: "fr_FR"), timeZone: utc)
        XCTAssertEqual(octText, "31 octobre 2023")
    }

    func testReaderSeamUsesCaptureDate() async {
        let text = await PrintDate.text(reader: FakeReader(date: capture), creation: creation,
                                        locale: Locale(identifier: "en_GB"), timeZone: utc)
        XCTAssertEqual(text, "19 December 2025")
    }

    func testReaderSeamFallsBackToCreation() async {
        let text = await PrintDate.text(reader: FakeReader(date: nil), creation: creation,
                                        locale: Locale(identifier: "en_GB"), timeZone: utc)
        XCTAssertEqual(text, "14 November 2023")
    }

    func testExifParser() {
        let date = ExifDateParser.parse("2025:12:19 11:40:00", timeZone: utc)
        XCTAssertEqual(date, capture)
        XCTAssertNil(ExifDateParser.parse("not a date", timeZone: utc))
    }

    func testMonthYearFormattingForGridHeader() {
        XCTAssertEqual(PrintDate.monthYear(for: capture, locale: Locale(identifier: "fr_FR"), timeZone: utc),
                       "Décembre 2025")
        XCTAssertEqual(PrintDate.monthYear(for: capture, locale: Locale(identifier: "en_US"), timeZone: utc),
                       "December 2025")
    }
}
