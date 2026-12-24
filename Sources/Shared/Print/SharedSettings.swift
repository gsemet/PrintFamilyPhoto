import Foundation

/// Where the print settings are kept: one store for the app and its share extension, through their App Group.
enum SharedSettings {
    static let appGroup = "group.net.xeberon.PrintFamilyPhoto"
    static let keys = [PaperFormat.defaultsKey] + DateStampSettings.Keys.all
    private static let migratedKey = "pfp.settings.movedToAppGroup"

    /// The store for every read and write of the settings.
    nonisolated(unsafe) static let store = resolve(
        shared: groupDefaults(),
        standard: .standard,
        isExtension: Bundle.main.bundlePath.hasSuffix(".appex")
    )

    /// `nil` without the App Group entitlement, as in an unsigned build. `UserDefaults(suiteName:)` alone
    /// does not tell: it then returns a store that the other process does not see.
    private static func groupDefaults() -> UserDefaults? {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) != nil else {
            return nil
        }
        return UserDefaults(suiteName: appGroup)
    }

    /// Picks the store and, in the app, moves the settings saved by earlier versions into it, once. A value
    /// already in the shared store is newer: it stays. The extension moves nothing, because it cannot read the
    /// app's own settings and its own would take their place.
    static func resolve(shared: UserDefaults?, standard: UserDefaults, isExtension: Bool) -> UserDefaults {
        guard let shared else { return standard }
        guard !isExtension, !standard.bool(forKey: migratedKey) else { return shared }
        for key in keys where shared.object(forKey: key) == nil {
            if let value = standard.object(forKey: key) { shared.set(value, forKey: key) }
        }
        standard.set(true, forKey: migratedKey)
        return shared
    }
}
