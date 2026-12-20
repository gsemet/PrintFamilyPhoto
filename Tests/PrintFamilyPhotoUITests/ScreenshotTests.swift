import XCTest

/// Walks the main screens and attaches a screenshot of each one.
/// CI runs it with `scripts/screenshots.sh`, which loads the sample photos first.
final class ScreenshotTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launch()
        app.allowPhotoLibraryIfAsked()
    }

    func testCaptureMainScreens() {
        let cells = app.scrollViews.buttons
        if !cells.element(boundBy: 0).waitForExistence(timeout: 30) {
            capture("0-grid-missing")
            print("UI hierarchy:\n\(app.debugDescription)")
            XCTFail("The grid shows no photo")
            return
        }
        pause()
        capture("1-grid")

        // Our sample photos are the last cells (they are dated after Apple's 2009 ones).
        cells.element(boundBy: cells.count - 1).tap()
        pause()
        capture("2-full-screen")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.buttons["Select"].tap()
        pause(1)
        for offset in 1...3 {
            cells.element(boundBy: cells.count - offset).tap()
            pause(1)
        }
        capture("3-selection")

        let printButton = app.buttons["Print"].firstMatch
        XCTAssertTrue(printButton.waitForExistence(timeout: 10), "No Print button in Select mode")
        printButton.tap()
        XCTAssertTrue(app.navigationBars["Print Preview"].waitForExistence(timeout: 10))
        pause(4)
        capture("4-print-preview")
    }

    private func pause(_ seconds: TimeInterval = 2) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
