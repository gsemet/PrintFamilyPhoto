import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

/// Turns the images received from a share sheet into print pages.
/// Plain Swift apart from `NSItemProvider`, so unit tests cover the file and date rules.
enum SharedPhotoLoader {
    /// Longest side, in pixels, of a decoded photo: the same limit as the app, so many large shared
    /// photos stay under the extension's memory limit.
    static let maxPixelSize = 2400

    /// A page from an image file: EXIF capture date, else the file's creation date, else no date.
    /// The image is decoded as a thumbnail (orientation applied), never at full size.
    static func page(fileURL: URL, locale: Locale = .current, timeZone: TimeZone = .current) -> PrintPage? {
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
        return PrintPage.make(id: fileURL.lastPathComponent + UUID().uuidString,
                              image: UIImage(cgImage: cgImage),
                              captureDate: ImageMetadata.captureDate(from: source, timeZone: timeZone),
                              creation: attributes?[.creationDate] as? Date,
                              locale: locale, timeZone: timeZone)
    }

    /// Pages for every image of the providers, in order. Items that are not readable images are skipped.
    static func pages(from providers: [NSItemProvider], locale: Locale = .current) async -> [PrintPage] {
        var pages: [PrintPage] = []
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            if let page = await page(from: provider, locale: locale) { pages.append(page) }
        }
        return pages
    }

    private static func page(from provider: NSItemProvider, locale: Locale) async -> PrintPage? {
        await withCheckedContinuation { continuation in
            // The file is deleted when the handler returns, so it is read inside it.
            _ = provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
                continuation.resume(returning: url.flatMap { page(fileURL: $0, locale: locale) })
            }
        }
    }
}
