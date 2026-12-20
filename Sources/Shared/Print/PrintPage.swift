import Foundation
import ImageIO
import UIKit

/// One page to print: a photo and its capture/creation date.
struct PrintPage: Identifiable, Sendable {
    let id: String
    let image: UIImage
    let date: Date?
    let locale: Locale
    let timeZone: TimeZone
    private let fallbackDateText: String?

    init(
        id: String,
        image: UIImage,
        date: Date? = nil,
        dateText: String? = nil,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) {
        self.id = id
        self.image = image
        self.date = date
        self.fallbackDateText = dateText
        self.locale = locale
        self.timeZone = timeZone
    }

    /// The date text using default (long, no time) formatting.
    var dateText: String? {
        formattedDate(using: DateStampSettings())
    }

    /// Formats the page's date according to `settings`.
    func formattedDate(using settings: DateStampSettings) -> String? {
        if let date {
            return PrintDate.text(
                date: date,
                format: settings.dateFormat,
                includeTime: settings.includeTime,
                locale: locale,
                timeZone: timeZone
            )
        }
        return fallbackDateText
    }

    /// Builds a page from image data: the date is the EXIF capture date, else `creation`, else none.
    static func make(id: String, data: Data, creation: Date?, locale: Locale = .current,
                     timeZone: TimeZone = .current) -> PrintPage? {
        guard let image = UIImage(data: data) else { return nil }
        let capture = ImageMetadata.captureDate(from: data, timeZone: timeZone)
        let resolved = PrintDate.chosen(capture: capture, creation: creation)
        return PrintPage(id: id, image: image, date: resolved, locale: locale, timeZone: timeZone)
    }

    /// Builds a page from an already decoded image and its capture date (`nil` when it has none).
    static func make(id: String, image: UIImage, captureDate: Date?, creation: Date?, locale: Locale = .current,
                     timeZone: TimeZone = .current) -> PrintPage {
        let resolved = PrintDate.chosen(capture: captureDate, creation: creation)
        return PrintPage(id: id, image: image, date: resolved, locale: locale, timeZone: timeZone)
    }
}

/// Reads metadata from image data.
enum ImageMetadata {
    /// The EXIF `DateTimeOriginal`, or `nil` when the data has none.
    static func captureDate(from data: Data, timeZone: TimeZone = .current) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return captureDate(from: source, timeZone: timeZone)
    }

    /// The EXIF `DateTimeOriginal` of an image source, or `nil` when it has none.
    static func captureDate(from source: CGImageSource, timeZone: TimeZone = .current) -> Date? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
        return ExifDateParser.parse(text, timeZone: timeZone)
    }
}
