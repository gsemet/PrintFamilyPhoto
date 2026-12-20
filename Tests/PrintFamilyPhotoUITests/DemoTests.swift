import XCTest

/// The two demo use cases, recorded as videos by `scripts/screenshots.sh`.
/// Both verify opening the AirPrint Options sheet without submitting a real print job.
@MainActor
final class DemoTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// (a) Open the app, select two photos, tap Print, change paper formats, swipe between pages,
    /// and verify that the AirPrint Options sheet opens cleanly.
    func testDemoPrintFromApp() {
        let app = XCUIApplication()
        app.launch()
        app.allowPhotoLibraryIfAsked()
        let cells = app.collectionViews.cells
        XCTAssertTrue(cells.element(boundBy: 0).waitForExistence(timeout: 30), "The grid shows no photo")
        mark("a.start")
        pause(2)
        attachScreenshot(app, name: "a1-grid")
        app.buttons["Select"].tap()
        pause(1.5)
        XCTAssertGreaterThanOrEqual(cells.count, 2, "Need at least 2 photos in grid")
        cells.element(boundBy: cells.count - 1).tap()
        pause(1.5) // the selection animation ends before the screenshot
        attachScreenshot(app, name: "a2-select-one")
        cells.element(boundBy: cells.count - 2).tap()
        pause(1.5)
        attachScreenshot(app, name: "a3-select-two")
        let printButton = app.buttons["Print"].firstMatch
        XCTAssertTrue(printButton.waitForExistence(timeout: 10), "No Print button in Select mode")
        printButton.tap()
        XCTAssertTrue(app.navigationBars["Print Preview"].waitForExistence(timeout: 10))
        pause(3)
        attachScreenshot(app, name: "a4-preview-10x15")
        app.swipeLeft()
        pause(1.5)
        attachScreenshot(app, name: "a5-preview-10x15-second")
        app.swipeRight()
        pause(1)
        for (label, name) in [("13x18", "a6-preview-13x18"), ("A4", "a7-preview-a4")] {
            app.buttons[label].tap()
            pause(2)
            attachScreenshot(app, name: name)
        }
        app.buttons["10x15"].tap()
        pause(1)
        app.buttons["Print"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Options"].waitForExistence(timeout: 10),
                      "AirPrint Options sheet did not open from Print Preview")
        pause(2)
        mark("a.end")
    }

    /// (b) In Photos select two photos (ours, the newest), tap Share, choose Print Family Photo,
    /// see the preview of the two photos, swipe between them, and verify AirPrint opens in the extension.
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
        let grid = photos.images.matching(identifier: "PXGGridLayout-Info")
        // Tap at the centre of the cell: the Photos grid reports its cells as not hittable.
        // The newest photos are at the end of the grid and are ours.
        let centre = CGVector(dx: 0.5, dy: 0.5)
        XCTAssertGreaterThanOrEqual(grid.count, 2, "Need at least 2 photos in Photos grid")
        grid.element(boundBy: grid.count - 1).coordinate(withNormalizedOffset: centre).tap()
        pause(1)
        grid.element(boundBy: grid.count - 2).coordinate(withNormalizedOffset: centre).tap()
        pause(1.5) // the checkmarks finish animating
        attachScreenshot(photos, name: "b1-photos-selection")
        let share = photos.buttons["Share"]
        XCTAssertTrue(share.waitForExistence(timeout: 5), "Photos shows no Share button")
        share.tap()
        let entry = photos.cells["Print Family Photo"]
        if !entry.waitForExistence(timeout: 10) {
            attachScreenshot(photos, name: "share-sheet-missing-entry")
            XCTFail("Print Family Photo is not in the share sheet")
            return
        }
        pause(1)
        attachScreenshot(photos, name: "b2-share-sheet")
        entry.tap()
        mark("b.cutfrom") // the share sheet stays still until the extension is shown: cut out of the clip
        XCTAssertTrue(photos.navigationBars["Print Preview"].waitForExistence(timeout: 20))
        mark("b.cutto")
        pause(2)
        attachScreenshot(photos, name: "5-share-preview")
        photos.swipeLeft()
        pause(2)
        attachScreenshot(photos, name: "6-share-preview-second")
        let sharePrint = photos.buttons["Print"].firstMatch
        XCTAssertTrue(sharePrint.waitForExistence(timeout: 10), "No Print button in Share Extension preview")
        sharePrint.tap()
        XCTAssertTrue(photos.navigationBars["Options"].waitForExistence(timeout: 15),
                      "AirPrint Options sheet did not open inside the Share Extension")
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
        // The notification request comes from the system, about ten seconds after Photos opens. Wait for
        // it, refuse it and wait until it is gone, so that no clip shows it.
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        // The button's label has a typographic apostrophe: match on its first and last letters instead.
        let label = NSPredicate(format: "label BEGINSWITH 'Don' AND label ENDSWITH 'Allow'")
        let deny = springboard.alerts.buttons.matching(label).firstMatch
        let denyInPhotos = photos.alerts.buttons.matching(label).firstMatch
        let deadline = Date().addingTimeInterval(45)
        while Date() < deadline && !deny.exists && !denyInPhotos.exists { pause(0.5) }
        if deny.exists { deny.tap() } else if denyInPhotos.exists { denyInPhotos.tap() }
        // The dialog fades out: give it a few seconds, without failing the test if it lingers.
        let fade = Date().addingTimeInterval(10)
        while (deny.exists || denyInPhotos.exists) && Date() < fade { pause(0.5) }
        pause(1)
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
