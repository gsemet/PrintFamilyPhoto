import Foundation
import ImageIO
import UIKit

/// Backing image storage for a `PrintPage`: either already decoded in memory or lazily decoded from disk.
enum PrintPageImageSource: Sendable {
    case image(UIImage)
    case file(url: URL, pixelSize: CGSize, maxPixelSize: Int)
}

/// One page to print: a photo and its capture/creation date.
struct PrintPage: Identifiable, Sendable {
    let id: String
    let source: PrintPageImageSource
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
        self.source = .image(image)
        self.date = date
        self.fallbackDateText = dateText
        self.locale = locale
        self.timeZone = timeZone
    }

    init(
        id: String,
        fileURL: URL,
        pixelSize: CGSize,
        maxPixelSize: Int,
        date: Date? = nil,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) {
        self.id = id
        self.source = .file(url: fileURL, pixelSize: pixelSize, maxPixelSize: maxPixelSize)
        self.date = date
        self.fallbackDateText = nil
        self.locale = locale
        self.timeZone = timeZone
    }

    /// Oriented dimensions of the photo without decoding its full pixel buffer.
    var imageSize: CGSize {
        switch source {
        case .image(let image): return image.size
        case .file(_, let pixelSize, _): return pixelSize
        }
    }

    /// Decodes the image on demand (bounded by `maxPixelSize` when disk-backed).
    func loadImage(maxPixelSize: Int? = nil) -> UIImage? {
        switch source {
        case .image(let image):
            return image
        case .file(let url, _, let defaultLimit):
            let limit = maxPixelSize.map { min($0, defaultLimit) } ?? defaultLimit
            return ImageMetadata.decodeThumbnail(at: url, maxPixelSize: limit)
        }
    }

    /// Decoded image convenience accessor for in-memory callers and tests.
    var image: UIImage {
        loadImage() ?? UIImage()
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

/// Reads metadata and downsampled bitmaps from image sources without holding full images in memory.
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

    /// Oriented pixel dimensions read from image headers without decoding pixels.
    static func pixelSize(from source: CGImageSource) -> CGSize? {
        guard CGImageSourceGetCount(source) > 0,
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue,
              width > 0, height > 0 else { return nil }
        let orientation = (properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        // EXIF orientations 5...8 swap width and height.
        if (5...8).contains(orientation) {
            return CGSize(width: height, height: width)
        }
        return CGSize(width: width, height: height)
    }

    /// Clamps `size` proportionally so its longest side does not exceed `maxPixelSize` (never enlarges).
    static func clampedSize(_ size: CGSize, maxPixelSize: Int) -> CGSize {
        let longest = max(size.width, size.height)
        let limit = CGFloat(max(1, maxPixelSize))
        guard longest > limit else { return size }
        let scale = limit / longest
        return CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
    }

    /// Decodes an orientation-applied thumbnail from disk inside an autorelease pool.
    static func decodeThumbnail(at fileURL: URL, maxPixelSize: Int) -> UIImage? {
        autoreleasepool {
            guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else { return nil }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
            ]
            guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
                return nil
            }
            return UIImage(cgImage: cgImage)
        }
    }
}
