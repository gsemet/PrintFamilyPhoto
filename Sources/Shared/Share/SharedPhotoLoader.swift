import Foundation
import ImageIO
import os
import UIKit
import UniformTypeIdentifiers

/// Turns the images received from a share sheet into print pages.
/// Plain Swift apart from `NSItemProvider`, so unit tests cover the file and date rules.
enum SharedPhotoLoader {
    /// Longest side, in pixels, for small batches (stays well within the 120 MB extension limit).
    static let maxPixelSize = 2400

    /// Scales decode resolution down for larger batches so the share extension stays under iOS Jetsam limits.
    static func targetPixelSize(forCount count: Int) -> Int {
        switch count {
        case ...6: return maxPixelSize
        case 7...12: return 1600
        default: return 1200
        }
    }

    /// A page from an image file: EXIF capture date, else the file's creation date, else no date.
    /// The image is decoded as a thumbnail (orientation applied), never at full size.
    static func page(
        fileURL: URL,
        maxPixelSize: Int = maxPixelSize,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> PrintPage? {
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
            let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
            return PrintPage.make(
                id: fileURL.lastPathComponent + UUID().uuidString,
                image: UIImage(cgImage: cgImage),
                captureDate: ImageMetadata.captureDate(from: source, timeZone: timeZone),
                creation: attributes?[.creationDate] as? Date,
                locale: locale,
                timeZone: timeZone
            )
        }
    }

    /// Pages for every image of the providers, in order. Items that are not readable images are skipped.
    @MainActor
    static func pages(from providers: [NSItemProvider], locale: Locale = .current) async -> [PrintPage] {
        let imageProviders = providers.filter {
            $0.hasItemConformingToTypeIdentifier(UTType.image.identifier)
        }
        let pixelLimit = targetPixelSize(forCount: imageProviders.count)
        var pages: [PrintPage] = []
        pages.reserveCapacity(imageProviders.count)
        for provider in imageProviders {
            if Task.isCancelled { break }
            if let page = await page(from: provider, maxPixelSize: pixelLimit, locale: locale) {
                pages.append(page)
            }
        }
        return pages
    }

    @MainActor
    private static func page(
        from provider: NSItemProvider,
        maxPixelSize: Int,
        locale: Locale
    ) async -> PrintPage? {
        let resumed = OSAllocatedUnfairLock(initialState: false)
        return await withCheckedContinuation { continuation in
            // The file is deleted when the handler returns, so it is read inside it.
            _ = provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
                let shouldResume = resumed.withLock { done -> Bool in
                    guard !done else { return false }
                    done = true
                    return true
                }
                guard shouldResume else { return }
                let loaded = url.flatMap { page(fileURL: $0, maxPixelSize: maxPixelSize, locale: locale) }
                continuation.resume(returning: loaded)
            }
        }
    }
}
