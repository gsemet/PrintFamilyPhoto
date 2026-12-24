import XCTest
@testable import PrintFamilyPhoto

@MainActor
final class SharedSettingsTests: XCTestCase {
    private let custom = DateStampSettings(verticalPosition: .top, horizontalAlignment: .trailing,
                                           dateFormat: DateDisplayFormat.long.next, includeTime: true,
                                           style: .frostedPill)

    override func setUp() { clear() }
    override func tearDown() { clear() }

    private nonisolated func clear() {
        for suite in ["app", "shared", "extension"] {
            UserDefaults.standard.removePersistentDomain(forName: "SharedSettingsTests.\(suite)")
        }
    }

    private func defaults(_ name: String) throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: "SharedSettingsTests.\(name)"))
    }

    private func appStore() throws -> UserDefaults {
        SharedSettings.resolve(shared: try defaults("shared"), standard: try defaults("app"), isExtension: false)
    }

    private func extensionStore() throws -> UserDefaults {
        SharedSettings.resolve(shared: try defaults("shared"), standard: try defaults("extension"), isExtension: true)
    }

    private func model(_ store: UserDefaults) -> PrintPreviewModel { PrintPreviewModel(defaults: store) { [] } }

    func testEverySettingSurvivesARelaunchAndIsSharedBothWays() throws {
        let app = model(try appStore())
        app.format = .a4Paper
        app.dateSettings = custom
        for store in [try appStore(), try extensionStore()] {
            XCTAssertEqual(model(store).format, .a4Paper)
            XCTAssertEqual(model(store).dateSettings, custom)
        }
        let share = model(try extensionStore())
        share.format = .thirteenByEighteen
        share.dateSettings = DateStampSettings()
        XCTAssertEqual(model(try appStore()).format, .thirteenByEighteen)
        XCTAssertEqual(model(try appStore()).dateSettings, DateStampSettings())
    }

    func testUpgradeMovesTheSettingsOfTheAppWhenItRunsFirst() throws {
        PaperFormat.a4Paper.saveAsDefault(to: try defaults("app"))
        custom.save(to: try defaults("app"))
        _ = try appStore()
        XCTAssertEqual(PaperFormat.loadDefault(from: try extensionStore()), .a4Paper)
        XCTAssertEqual(DateStampSettings.load(from: try extensionStore()), custom)
    }

    /// Opening the extension writes nothing, and changing one setting there writes that one only.
    func testUpgradeStillMovesTheRestWhenTheExtensionRunsFirst() throws {
        PaperFormat.a4Paper.saveAsDefault(to: try defaults("app"))
        custom.save(to: try defaults("app"))
        // The extension's own settings, from an earlier version, are not those of the app.
        PaperFormat.thirteenByEighteen.saveAsDefault(to: try defaults("extension"))

        let share = model(try extensionStore())
        share.reloadSettings()
        for key in SharedSettings.keys { XCTAssertNil(try defaults("shared").object(forKey: key), key) }
        share.dateSettings.style = .vintageAmber

        var expected = custom
        expected.style = .vintageAmber
        let app = model(try appStore())
        XCTAssertEqual(app.format, .a4Paper)
        XCTAssertEqual(app.dateSettings, expected)
    }

    func testUpgradeHappensOnce() throws {
        PaperFormat.a4Paper.saveAsDefault(to: try defaults("app"))
        let store = try appStore()
        store.removeObject(forKey: PaperFormat.defaultsKey)
        XCTAssertEqual(PaperFormat.loadDefault(from: try appStore()), .tenByFifteen)
    }

    func testWithoutTheAppGroupSettingsStayInTheStandardStore() throws {
        let standard = try defaults("app")
        PaperFormat.a4Paper.saveAsDefault(to: standard)
        let store = SharedSettings.resolve(shared: nil, standard: standard, isExtension: false)
        XCTAssertTrue(store === standard)
        model(store).dateSettings = custom
        XCTAssertEqual(model(store).format, .a4Paper)
        XCTAssertEqual(model(store).dateSettings, custom)
        // The App Group becomes available later: nothing was lost.
        XCTAssertEqual(DateStampSettings.load(from: try appStore()), custom)
    }

    func testOpenPreviewTakesUpChangesOfTheOtherProcess() throws {
        let app = model(try appStore())
        let share = model(try extensionStore())
        share.format = .a4Paper
        share.dateSettings = custom
        XCTAssertEqual(app.format, .tenByFifteen)
        app.reloadSettings()
        XCTAssertEqual(app.format, .a4Paper)
        XCTAssertEqual(app.dateSettings, custom)
    }
}
