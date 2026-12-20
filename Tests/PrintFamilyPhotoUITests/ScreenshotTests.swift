import XCTest

/// Walks the main screens and attaches a screenshot of each one.
/// CI runs it with `scripts/screenshots.sh`, which loads the sample photos first.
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
        pause()
        capture(app, "1-grid")

        // Our sample photos are the last cells (they are dated after Apple's 2009 ones).
        cells.element(boundBy: cells.count - 1).tap()
        pause()
        capture(app, "2-full-screen")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.buttons["Select"].tap()
        pause(1)
        XCTAssertGreaterThanOrEqual(cells.count, 3, "Need at least 3 photos in grid")
        for offset in 1...3 {
            cells.element(boundBy: cells.count - offset).tap()
            pause(1)
        }
        capture(app, "3-selection")

        let printButton = app.buttons["Print"].firstMatch
        XCTAssertTrue(printButton.waitForExistence(timeout: 10), "No Print button in Select mode")
        printButton.tap()
        XCTAssertTrue(app.navigationBars["Print Preview"].waitForExistence(timeout: 10))
        pause(4)
        capture(app, "4-print-preview")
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
        pause(1.5)
        let screenWidth = app.frame.width
        for label in ["Datumsformat", "Uhrzeit anzeigen"] {
            let button = app.buttons[label].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5), "Missing button \(label)")
            XCTAssertLessThanOrEqual(button.frame.maxX, screenWidth + 1, "Button \(label) clipped horizontally")
        }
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
