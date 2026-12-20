import XCTest
@testable import PrintFamilyPhoto

final class LocalizationTests: XCTestCase {
    private let languages = ["en", "fr", "es", "de", "it", "pt", "ja", "ko", "zh-Hans", "ar"]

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

    private func keys(of language: String) throws -> Set<String> {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "Localizable", ofType: "strings",
                                                  inDirectory: nil, forLocalization: language))
        let table = try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
        return Set(table.keys)
    }
}
