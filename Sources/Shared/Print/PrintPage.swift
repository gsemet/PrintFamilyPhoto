import Foundation
import ImageIO
import UIKit

/// One page to print: a photo and the date text under it.
struct PrintPage: Identifiable {
    let id: String
    let image: UIImage
    let dateText: String?

    /// Builds a page from image data: the date is the EXIF capture date, else `creation`, else none.
    static func make(id: String, data: Data, creation: Date?, locale: Locale = .current,
                     timeZone: TimeZone = .current) -> PrintPage? {
        guard let image = UIImage(data: data) else { return nil }
        let text = PrintDate.text(capture: ImageMetadata.captureDate(from: data, timeZone: timeZone),
                                  creation: creation, locale: locale, timeZone: timeZone)
        return PrintPage(id: id, image: image, dateText: text)
    }
}

/// Reads metadata from image data.
enum ImageMetadata {
    /// The EXIF `DateTimeOriginal`, or `nil` when the data has none.
    static func captureDate(from data: Data, timeZone: TimeZone = .current) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
        return ExifDateParser.parse(text, timeZone: timeZone)
    }
}
