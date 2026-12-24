import Foundation

/// Vertical placement of the printed date on the photo.
enum DateVerticalPosition: String, CaseIterable, Identifiable {
    case top
    case bottom

    var id: String { rawValue }
}

/// Horizontal alignment of the printed date on the photo.
enum DateHorizontalAlignment: String, CaseIterable, Identifiable {
    case leading
    case center
    case trailing

    var id: String { rawValue }
}

/// Format of the printed date text.
enum DateDisplayFormat: String, CaseIterable, Identifiable {
    case long
    case short
    case iso

    var id: String { rawValue }

    /// Localized label for the preview toggle pill.
    var labelKey: String {
        switch self {
        case .long: return "Long"
        case .short: return "Short"
        case .iso: return "ISO"
        }
    }

    /// Next format in the long -> short -> iso -> long cycle.
    var next: DateDisplayFormat {
        let all = Self.allCases
        guard let index = all.firstIndex(of: self) else { return .long }
        return all[(index + 1) % all.count]
    }
}

/// Visual rendering style for the date stamp (options 1 through 6).
enum DateRenderStyle: String, CaseIterable, Identifiable {
    /// 1. Pure white text with soft diffused shadow.
    case whiteShadow
    /// 2. Pure white text with thin rounded dark outline.
    case whiteDarkOutline
    /// 3. Vintage film camera warm amber monospace stamp.
    case vintageAmber
    /// 4. Editorial italic serif in warm off-white with subtle shadow.
    case editorialSerif
    /// 5. Translucent smoked capsule pill with crisp white text.
    case frostedPill
    /// 6. Minimal white Polaroid-style bottom/top strip with charcoal text.
    case whiteStrip

    var id: String { rawValue }

    /// 1-based number shown in the preview switcher (1...6).
    var number: Int {
        switch self {
        case .whiteShadow: return 1
        case .whiteDarkOutline: return 2
        case .vintageAmber: return 3
        case .editorialSerif: return 4
        case .frostedPill: return 5
        case .whiteStrip: return 6
        }
    }

    /// Next style in the 1 -> 2 -> 3 -> 4 -> 5 -> 6 -> 1 cycle.
    var next: DateRenderStyle {
        let all = Self.allCases
        guard let index = all.firstIndex(of: self) else { return .whiteShadow }
        return all[(index + 1) % all.count]
    }
}

/// User-configurable date stamp preferences, persisted in `SharedSettings.store`.
struct DateStampSettings: Equatable, Sendable {
    var verticalPosition: DateVerticalPosition
    var horizontalAlignment: DateHorizontalAlignment
    var dateFormat: DateDisplayFormat
    var includeTime: Bool
    var style: DateRenderStyle

    init(
        verticalPosition: DateVerticalPosition = .bottom,
        horizontalAlignment: DateHorizontalAlignment = .center,
        dateFormat: DateDisplayFormat = .long,
        includeTime: Bool = false,
        style: DateRenderStyle = .whiteShadow
    ) {
        self.verticalPosition = verticalPosition
        self.horizontalAlignment = horizontalAlignment
        self.dateFormat = dateFormat
        self.includeTime = includeTime
        self.style = style
    }

    enum Keys {
        static let verticalPosition = "pfp.date.verticalPosition"
        static let horizontalAlignment = "pfp.date.horizontalAlignment"
        static let dateFormat = "pfp.date.format"
        static let includeTime = "pfp.date.includeTime"
        static let style = "pfp.date.style"
        static let all = [verticalPosition, horizontalAlignment, dateFormat, includeTime, style]
    }

    static func load(from defaults: UserDefaults = SharedSettings.store) -> DateStampSettings {
        let vertical = defaults.string(forKey: Keys.verticalPosition)
            .flatMap(DateVerticalPosition.init(rawValue:)) ?? .bottom
        let horizontal = defaults.string(forKey: Keys.horizontalAlignment)
            .flatMap(DateHorizontalAlignment.init(rawValue:)) ?? .center
        let format = defaults.string(forKey: Keys.dateFormat)
            .flatMap(DateDisplayFormat.init(rawValue:)) ?? .long
        let time = defaults.object(forKey: Keys.includeTime) as? Bool ?? false
        let style = defaults.string(forKey: Keys.style)
            .flatMap(DateRenderStyle.init(rawValue:)) ?? .whiteShadow
        return DateStampSettings(
            verticalPosition: vertical,
            horizontalAlignment: horizontal,
            dateFormat: format,
            includeTime: time,
            style: style
        )
    }

    /// Writes only what differs from `previous`: a default value that the user did not choose must neither hide
    /// a setting not yet moved from an earlier version, nor undo a change made by the other process.
    func save(to defaults: UserDefaults = SharedSettings.store, changedFrom previous: DateStampSettings? = nil) {
        func write<Value: Equatable>(_ path: KeyPath<Self, Value>, _ key: String, _ stored: (Value) -> Any) {
            let value = self[keyPath: path]
            if previous?[keyPath: path] != value { defaults.set(stored(value), forKey: key) }
        }
        write(\.verticalPosition, Keys.verticalPosition) { $0.rawValue }
        write(\.horizontalAlignment, Keys.horizontalAlignment) { $0.rawValue }
        write(\.dateFormat, Keys.dateFormat) { $0.rawValue }
        write(\.includeTime, Keys.includeTime) { $0 }
        write(\.style, Keys.style) { $0.rawValue }
    }
}
