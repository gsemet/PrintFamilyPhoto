import XCTest

/// The two demo use cases, recorded as videos by `scripts/screenshots.sh`.
/// Neither goes as far as the AirPrint sheet.
final class DemoTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// (a) Open the app, select a photo, tap Print, see the preview with the date at the bottom.
    func testDemoPrintFromApp() {
        let app = XCUIApplication()
        app.launch()
        app.allowPhotoLibraryIfAsked()
        let firstPhoto = app.scrollViews.buttons.element(boundBy: 0)
        XCTAssertTrue(firstPhoto.waitForExistence(timeout: 30), "The grid shows no photo")
        mark("a.start")
        pause(2)
        app.buttons["Select"].tap()
        pause(1)
        app.scrollViews.buttons.element(boundBy: 1).tap()
        pause(1.5)
        let printButton = app.buttons["Print"].firstMatch
        XCTAssertTrue(printButton.waitForExistence(timeout: 10), "No Print button in Select mode")
        printButton.tap()
        XCTAssertTrue(app.navigationBars["Print Preview"].waitForExistence(timeout: 10))
        pause(5)
        mark("a.end")
    }

    /// (b) In Photos select a photo, tap Share, select another, choose Print Family Photo,
    /// see the preview of the two photos and swipe between them.
    func testDemoShareFromPhotos() {
        let photos = XCUIApplication(bundleIdentifier: "com.apple.mobileslideshow")
        photos.launch()
        dismissOnboarding(photos)
        let select = photos.buttons["Select"]
        XCTAssertTrue(select.waitForExistence(timeout: 30), "Photos shows no Select button")
        mark("b.start")
        pause(2)
        select.tap()
        pause(1)
        attachScreenshot(photos, name: "photos-select-mode")
        let grid = photos.images.matching(identifier: "PXGGridLayout-Info")
        // Tap at the centre of the cell: the Photos grid reports its cells as not hittable.
        grid.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        pause(1)
        grid.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        pause(1)
        let share = photos.buttons["Share"]
        XCTAssertTrue(share.waitForExistence(timeout: 5), "Photos shows no Share button")
        share.tap()
        pause(2)
        let entry = photos.cells["Print Family Photo"]
        if !entry.waitForExistence(timeout: 10) {
            attachScreenshot(photos, name: "share-sheet-missing-entry")
            XCTFail("Print Family Photo is not in the share sheet")
            return
        }
        entry.tap()
        XCTAssertTrue(photos.navigationBars["Print Preview"].waitForExistence(timeout: 20))
        pause(3)
        attachScreenshot(photos, name: "5-share-preview")
        photos.swipeLeft()
        pause(2)
        attachScreenshot(photos, name: "6-share-preview-second")
        photos.swipeRight()
        pause(2)
        mark("b.end")
    }

    private func dismissOnboarding(_ photos: XCUIApplication) {
        // "What's New in Photos" appears a few seconds after the first launch on a fresh simulator and
        // hides the grid: wait for it, then clear any other first-run screen.
        let whatsNew = photos.buttons["Continue"]
        if whatsNew.waitForExistence(timeout: 20) { whatsNew.tap() }
        for label in ["Not Now", "Close", "Done"] {
            let button = photos.buttons[label]
            if button.waitForExistence(timeout: 1) { button.tap() }
        }
    }

    private func attachScreenshot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Writes the current time to /tmp/pfp-markers/<name>. `scripts/screenshots.sh` uses these marks to
    /// cut the dead time before and after the demo out of the recording. The test runs on the Mac, so
    /// /tmp is the Mac's.
    private func mark(_ name: String) {
        let folder = "/tmp/pfp-markers"
        try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try? String(Date().timeIntervalSince1970).write(toFile: "\(folder)/\(name)", atomically: true, encoding: .utf8)
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }
}
