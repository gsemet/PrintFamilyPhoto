import Foundation

/// Picks the date printed on a photo and formats it.
enum PrintDate {
    /// The capture date, with the creation date as fallback.
    static func chosen(capture: Date?, creation: Date?) -> Date? {
        capture ?? creation
    }

    /// Formats a photo date using the requested display format and optional time.
    static func text(
        capture: Date?,
        creation: Date?,
        format: DateDisplayFormat = .long,
        includeTime: Bool = false,
        locale: Locale,
        timeZone: TimeZone = .current
    ) -> String? {
        guard let date = chosen(capture: capture, creation: creation) else { return nil }
        return text(date: date, format: format, includeTime: includeTime, locale: locale, timeZone: timeZone)
    }

    /// Formats a resolved date using either the localized long style or ISO (`yyyy/MM/dd`).
    static func text(
        date: Date?,
        format: DateDisplayFormat = .long,
        includeTime: Bool = false,
        locale: Locale,
        timeZone: TimeZone = .current
    ) -> String? {
        guard let date else { return nil }
        switch format {
        case .long:
            let timeStyle: Date.FormatStyle.TimeStyle = includeTime ? .shortened : .omitted
            let style = Date.FormatStyle(date: .long, time: timeStyle, locale: locale, timeZone: timeZone)
            return date.formatted(style)
        case .short:
            let timeStyle: Date.FormatStyle.TimeStyle = includeTime ? .shortened : .omitted
            let style = Date.FormatStyle(date: .numeric, time: timeStyle, locale: locale, timeZone: timeZone)
            return date.formatted(style)
        case .iso:
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = timeZone
            formatter.dateFormat = includeTime ? "yyyy/MM/dd HH:mm" : "yyyy/MM/dd"
            return formatter.string(from: date)
        }
    }

    /// Month and year label for the floating grid scroll indicator (e.g. "December 2026" / "décembre 2026").
    static func monthYear(for date: Date, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        let style = Date.FormatStyle(locale: locale, timeZone: timeZone)
            .month(.wide)
            .year()
        let formatted = date.formatted(style)
        return formatted.prefix(1).uppercased(with: locale) + formatted.dropFirst()
    }
}

/// Parses the EXIF `DateTimeOriginal` string ("2026:12:19 14:30:00").
enum ExifDateParser {
    static func parse(_ string: String, timeZone: TimeZone = .current) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: string)
    }
}

/// Seam over reading the EXIF capture date of a photo, so `PrintDate` needs no PhotoKit in tests.
protocol CaptureDateReading {
    func captureDate() async -> Date?
}

extension PrintDate {
    /// Resolves the chosen date for a photo: EXIF capture date from `reader`, else `creation`.
    static func resolvedDate(reader: CaptureDateReading, creation: Date?) async -> Date? {
        let capture = await reader.captureDate()
        return chosen(capture: capture, creation: creation)
    }

    /// The date text for a photo: EXIF capture date from `reader`, else `creation`.
    static func text(reader: CaptureDateReading, creation: Date?, locale: Locale,
                     timeZone: TimeZone = .current) async -> String? {
        let capture = await reader.captureDate()
        return text(capture: capture, creation: creation, locale: locale, timeZone: timeZone)
    }
}
