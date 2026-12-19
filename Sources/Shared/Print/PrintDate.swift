import Foundation

/// Picks the date printed on a photo and formats it.
enum PrintDate {
    /// The capture date, with the creation date as fallback.
    static func chosen(capture: Date?, creation: Date?) -> Date? {
        capture ?? creation
    }

    /// A long date with no time, in the given locale. `nil` when the photo has no date.
    static func text(capture: Date?, creation: Date?, locale: Locale,
                     timeZone: TimeZone = .current) -> String? {
        guard let date = chosen(capture: capture, creation: creation) else { return nil }
        let style = Date.FormatStyle(date: .long, time: .omitted, locale: locale, timeZone: timeZone)
        return date.formatted(style)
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
    /// The date text for a photo: EXIF capture date from `reader`, else `creation`.
    static func text(reader: CaptureDateReading, creation: Date?, locale: Locale,
                     timeZone: TimeZone = .current) async -> String? {
        let capture = await reader.captureDate()
        return text(capture: capture, creation: creation, locale: locale, timeZone: timeZone)
    }
}
