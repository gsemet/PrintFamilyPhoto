import Foundation
import XCTest
@testable import PrintFamilyPhoto

final class LocalizationTests: XCTestCase {
    private let languages = ["en", "fr", "es", "de", "it", "pt", "ja", "ko", "zh-Hans", "ar"]
    private let utc = TimeZone(secondsFromGMT: 0) ?? .current
    private let sampleDate = Date(timeIntervalSince1970: 1_766_144_400) // 2025-12-19 11:40 UTC

    private func shareExtensionBundle() throws -> Bundle {
        let plugIns = try XCTUnwrap(Bundle.main.builtInPlugInsURL, "the app has no PlugIns folder")
        let url = plugIns.appendingPathComponent("PrintFamilyPhotoShare.appex")
        return try XCTUnwrap(Bundle(url: url), "the share extension is not embedded in the app")
    }

    private func assertStrings(in bundle: Bundle, target: String, file: StaticString = #filePath, line: UInt = #line) {
        for language in languages {
            let path = bundle.path(forResource: "Localizable", ofType: "strings", inDirectory: nil,
                                   forLocalization: language)
            XCTAssertNotNil(path, "\(target) lacks Localizable.strings for \(language)", file: file, line: line)
        }
    }

    func testAppBundleHasEveryLanguage() {
        assertStrings(in: Bundle.main, target: "app")
    }

    func testShareExtensionBundleHasEveryLanguage() throws {
        assertStrings(in: try shareExtensionBundle(), target: "share extension")
    }

    func testBothTargetsDeclareEveryLanguage() throws {
        for bundle in [Bundle.main, try shareExtensionBundle()] {
            let declared = Set(bundle.localizations)
            for language in languages {
                XCTAssertTrue(declared.contains(language), "\(bundle.bundleURL.lastPathComponent) lacks \(language)")
            }
        }
    }

    func testEveryLanguageDefinesTheSameKeysAsEnglish() throws {
        let english = try keys(of: "en")
        XCTAssertFalse(english.isEmpty)
        for language in languages where language != "en" {
            XCTAssertEqual(try keys(of: language), english, "keys differ in \(language)")
        }
    }

    func testDateFormattingAcrossMultipleLocales() {
        let french = PrintDate.text(date: sampleDate, format: .long, locale: Locale(identifier: "fr_FR"), timeZone: utc)
        XCTAssertEqual(french, "19 décembre 2025")

        let german = PrintDate.text(
            date: sampleDate, format: .short, locale: Locale(identifier: "de_DE"), timeZone: utc
        )
        XCTAssertEqual(german, "19.12.2025")

        let usShort = PrintDate.text(
            date: sampleDate, format: .short, locale: Locale(identifier: "en_US"), timeZone: utc
        )
        XCTAssertEqual(usShort, "12/19/2025")

        let japanese = PrintDate.text(
            date: sampleDate, format: .long, locale: Locale(identifier: "ja_JP"), timeZone: utc
        )
        XCTAssertEqual(japanese, "2025年12月19日")
    }

    func testPrivacyManifestAndComplianceMetadataInAppAndExtension() throws {
        XCTAssertNotNil(
            Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"),
            "Main app must bundle PrivacyInfo.xcprivacy"
        )
        XCTAssertEqual(
            Bundle.main.object(forInfoDictionaryKey: "ITSAppUsesNonExemptEncryption") as? Bool,
            false
        )
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let appBuild = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        XCTAssertNotNil(appVersion)
        XCTAssertNotNil(appBuild)

        let shareBundle = try shareExtensionBundle()
        XCTAssertNotNil(
            shareBundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"),
            "Share extension must bundle PrivacyInfo.xcprivacy"
        )
        XCTAssertEqual(
            shareBundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
            appVersion
        )
        XCTAssertEqual(
            shareBundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
            appBuild
        )
    }

    private func keys(of language: String) throws -> Set<String> {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "Localizable", ofType: "strings",
                                                  inDirectory: nil, forLocalization: language))
        let table = try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
        return Set(table.keys)
    }
}
