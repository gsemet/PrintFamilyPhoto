import XCTest

extension XCUIApplication {
    /// Taps "Allow Full Access" when the system asks for the photo library.
    /// On a fresh CI simulator `simctl privacy grant` does not always take effect.
    @MainActor
    func allowPhotoLibraryIfAsked() {
        if collectionViews.cells.firstMatch.exists { return }
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["Allow Full Access"]
        if allow.waitForExistence(timeout: 5) { allow.tap() }
    }
}
