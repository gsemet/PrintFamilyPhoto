import XCTest

extension XCUIApplication {
    /// Taps "Allow Full Access" (across test locales) when the system asks for the photo library.
    /// On a fresh CI simulator `simctl privacy grant` does not always take effect.
    @MainActor
    func allowPhotoLibraryIfAsked() {
        if collectionViews.cells.firstMatch.exists { return }
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let labels = [
            "Allow Full Access",
            "Autoriser l’accès complet",
            "Vollen Zugriff erlauben",
            "السماح بالوصول الكامل"
        ]
        for label in labels {
            let button = springboard.buttons[label]
            if button.exists {
                button.tap()
                return
            }
        }
        let allow = springboard.buttons["Allow Full Access"]
        if allow.waitForExistence(timeout: 3) { allow.tap() }
    }
}
