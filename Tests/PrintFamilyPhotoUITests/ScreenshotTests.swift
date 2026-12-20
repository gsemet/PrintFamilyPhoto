import XCTest

/// Comprehensive automated iOS Simulator UI verification suite.
/// Walks all key user journeys across English, French, German Dark Mode, and Arabic RTL,
/// attaching screenshots exported into PR comments and the live GitHub Pages report.
@MainActor
final class ScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testCaptureMainScreens() {
        let app = XCUIApplication()
        app.launch()
        app.allowPhotoLibraryIfAsked()
        let cells = app.collectionViews.cells
        if !cells.element(boundBy: 0).waitForExistence(timeout: 30) {
            capture(app, "0-grid-missing")
            XCTFail("The grid shows no photo")
            return
        }
        pause(1.5)
        capture(app, "1-grid")

        captureAboutAndCollections(in: app)
        captureFullScreenAndSelection(in: app, cells: cells)
        capturePreviewAndAirPrint(in: app)
    }

    /// Launches in German and Dark Mode to verify long labels and DateOptionsBar fit without clipping.
    func testGermanDarkModePreviewControlsFitScreen() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(de)", "-AppleLocale", "de_DE",
                                "-UIUserInterfaceStyle", "Dark"]
        app.launch()
        app.allowPhotoLibraryIfAsked()
        let cells = app.collectionViews.cells
        XCTAssertTrue(cells.element(boundBy: 0).waitForExistence(timeout: 30), "No photos in German grid")
        app.buttons["Auswählen"].tap()
        pause(0.5)
        cells.element(boundBy: cells.count - 1).tap()
        pause(0.5)
        app.buttons["Drucken"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Druckvorschau"].waitForExistence(timeout: 10))
        pause(2)
        capture(app, "9-german-dark-preview")
        let screenWidth = app.frame.width
        for label in ["Datumsformat", "Uhrzeit anzeigen"] {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5), "Missing button \(label)")
            XCTAssertLessThanOrEqual(button.frame.maxX, screenWidth + 1, "Button \(label) clipped horizontally")
        }
    }

    /// Launches in French to verify localized controls and French system date rendering.
    func testFrenchLocalizationGridAndPreview() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]
        app.launch()
        app.allowPhotoLibraryIfAsked()
        let cells = app.collectionViews.cells
        XCTAssertTrue(cells.element(boundBy: 0).waitForExistence(timeout: 30), "No photos in French grid")
        app.buttons["Sélectionner"].tap()
        pause(0.5)
        cells.element(boundBy: cells.count - 1).tap()
        pause(0.5)
        app.buttons["Imprimer"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Aperçu d’impression"].waitForExistence(timeout: 10))
        pause(2)
        capture(app, "10-french-preview")
    }

    /// Launches in Arabic to verify RTL layout and preview rendering.
    func testArabicRTLLayout() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(ar)", "-AppleLocale", "ar_SA"]
        app.launch()
        app.allowPhotoLibraryIfAsked()
        let cells = app.collectionViews.cells
        XCTAssertTrue(cells.element(boundBy: 0).waitForExistence(timeout: 30), "No photos in Arabic grid")
        app.buttons["تحديد"].tap()
        pause(0.5)
        cells.element(boundBy: cells.count - 1).tap()
        pause(0.5)
        app.buttons["طباعة"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["معاينة الطباعة"].waitForExistence(timeout: 10))
        pause(2)
        capture(app, "11-arabic-rtl-preview")
    }

    private func captureAboutAndCollections(in app: XCUIApplication) {
        let aboutButton = app.buttons["About"].firstMatch
        XCTAssertTrue(aboutButton.waitForExistence(timeout: 5), "Missing About button")
        aboutButton.tap()
        XCTAssertTrue(app.navigationBars["About"].waitForExistence(timeout: 5))
        pause(1)
        capture(app, "2-about")
        app.buttons["Done"].firstMatch.tap()
        pause(0.5)

        let collectionsTab = app.tabBars.buttons["Collections"].firstMatch
        XCTAssertTrue(collectionsTab.waitForExistence(timeout: 5), "Missing Collections tab")
        collectionsTab.tap()
        XCTAssertTrue(app.navigationBars["Collections"].waitForExistence(timeout: 5))
        pause(1.5)
        capture(app, "3-collections")
        app.tabBars.buttons["Photos"].firstMatch.tap()
        pause(0.5)
    }

    private func captureFullScreenAndSelection(in app: XCUIApplication, cells: XCUIElementQuery) {
        cells.element(boundBy: cells.count - 1).tap()
        pause(1.5)
        capture(app, "4-full-screen")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        pause(0.5)

        app.buttons["Select"].tap()
        pause(0.8)
        XCTAssertGreaterThanOrEqual(cells.count, 3, "Need at least 3 photos in grid")
        for offset in 1...3 {
            cells.element(boundBy: cells.count - offset).tap()
            pause(0.4)
        }
        XCTAssertTrue(app.navigationBars["3 Photos Selected"].waitForExistence(timeout: 5))
        capture(app, "5-selection")
    }

    private func capturePreviewAndAirPrint(in app: XCUIApplication) {
        let printButton = app.buttons["Print"].firstMatch
        XCTAssertTrue(printButton.waitForExistence(timeout: 10), "No Print button in Select mode")
        printButton.tap()
        XCTAssertTrue(app.navigationBars["Print Preview"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["page-counter"].waitForExistence(timeout: 5))
        pause(2.5)
        capture(app, "6-print-preview")

        app.buttons["13x18"].firstMatch.tap()
        let stylePredicate = NSPredicate(format: "label BEGINSWITH 'Date style'")
        let styleButton = app.buttons.matching(stylePredicate).firstMatch
        if styleButton.waitForExistence(timeout: 3) { styleButton.tap() }
        let formatButton = app.buttons["Date format"].firstMatch
        if formatButton.waitForExistence(timeout: 3) { formatButton.tap() }
        let timeButton = app.buttons["Include time"].firstMatch
        if timeButton.waitForExistence(timeout: 3) { timeButton.tap() }
        pause(2)
        capture(app, "7-date-options")

        app.buttons["Print"].firstMatch.tap()
        let optionsBar = app.navigationBars["Options"]
        XCTAssertTrue(optionsBar.waitForExistence(timeout: 10), "AirPrint Options sheet did not appear")
        pause(1.5)
        capture(app, "8-airprint-sheet")
        let dismissButton = optionsBar.buttons["Cancel"].exists
            ? optionsBar.buttons["Cancel"].firstMatch
            : optionsBar.buttons.element(boundBy: 0)
        if dismissButton.exists { dismissButton.tap() }
    }

    private func pause(_ seconds: TimeInterval = 2) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
