import Foundation
import ImageIO
import UIKit

/// Backing image storage for a `PrintPage`: decoded in memory or lazily decoded from disk.
enum PrintPageImageSource: Sendable {
    case image(UIImage)
    case file(url: URL, pixelSize: CGSize, maxPixelSize: Int)
    case staged(StagedPhoto)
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

    init(
        id: String,
        stagedPhoto: StagedPhoto,
        date: Date? = nil,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) {
        self.id = id
        self.source = .staged(stagedPhoto)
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
        case .staged(let photo): return photo.pixelSize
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
        case .staged(let photo):
            // Always at its own limit, so that a page looks the same at every render scale.
            return photo.image()
        }
    }

    /// The decoded photo of a staged page, whose exact size is only known once decoded; `nil` for other sources.
    func stagedImage() -> UIImage? {
        if case .staged(let photo) = source { return photo.image() }
        return nil
    }

    /// Decodes a staged photo ahead of its display; other sources have nothing to prepare.
    func prepareImage() {
        _ = stagedImage()
    }

    /// Whether a staged page has a photo to print (slow). Other sources are checked when their page is made.
    func isReadable() -> Bool {
        if case .staged(let photo) = source { return photo.isReadable() }
        return true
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
            CGImageSourceCreateWithURL(fileURL as CFURL, nil).flatMap {
                decodeThumbnail(from: $0, maxPixelSize: maxPixelSize)
            }
        }
    }

    /// Decodes an orientation-applied thumbnail of an image source.
    static func decodeThumbnail(from source: CGImageSource, maxPixelSize: Int) -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).map { UIImage(cgImage: $0) }
    }

    /// Whether a decoded photo shows anything. ImageIO decodes a damaged file to no pixels at all (HEIC), to
    /// zeros (PNG) or, when the file is cut short, to an even middle grey (JPEG).
    static func hasContent(_ image: CGImage) -> Bool {
        guard let data = image.dataProvider?.data as Data? else { return false }
        let pixelBytes = image.bitsPerPixel / 8
        let rowBytes = image.width * pixelBytes
        guard pixelBytes > 0, data.count >= (image.height - 1) * image.bytesPerRow + rowBytes else { return false }
        return data.withUnsafeBytes { bytes in
            guard let base = bytes.baseAddress else { return false }
            let first = bytes[0..<pixelBytes]
            // The alpha or unused byte is 255 in a decoded pixel, even a black one, and 0 where nothing was decoded.
            let isEmpty = image.bitsPerPixel >= 4 * image.bitsPerComponent && first.allSatisfy { $0 == 0 }
            let isGrey = first.contains(128) && first.allSatisfy { $0 == 128 || $0 == 255 }
            guard isEmpty || (isGrey && image.bitsPerComponent == 8) else { return true }
            return (0..<image.height).contains { row in
                let start = base + row * image.bytesPerRow
                return memcmp(start, base, pixelBytes) != 0
                    || memcmp(start, start + pixelBytes, rowBytes - pixelBytes) != 0
            }
        }
    }
}
