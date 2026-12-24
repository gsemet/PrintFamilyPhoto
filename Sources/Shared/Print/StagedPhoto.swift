import ImageIO
import UIKit
import UniformTypeIdentifiers

/// The compressed original of one photo, kept in a temporary file instead of as a decoded bitmap (about
/// 17 MB each), so that a large print batch does not fill the memory. The file goes away with the object.
final class StagedPhoto: @unchecked Sendable {
    /// Oriented size of the decoded image, to within a pixel: ImageIO does not say how it rounds a reduced size.
    /// Its orientation (portrait, landscape or square) is exact.
    let pixelSize: CGSize
    private let url: URL
    private let maxPixelSize: Int
    private let decodeLock = NSLock()
    private let needsCheck: Bool

    /// Decoded photos of the current batches. Small batches fit entirely; `NSCache` is thread-safe.
    private nonisolated(unsafe) static let decoded: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.totalCostLimit = 256 * 1024 * 1024
        return cache
    }()

    /// Emptied on first use in each process, before any photo is written to it.
    private static let directory = emptiedDirectory(
        at: FileManager.default.temporaryDirectory.appendingPathComponent("pfp-print", isDirectory: true)
    )

    /// Deletes the files left behind by a process that was killed during a preview. Safe at any time: the
    /// folder is emptied once per process, so the photos of an open preview are never touched.
    static func removeLeftovers() {
        _ = directory
    }

    static func emptiedDirectory(at folder: URL) -> URL {
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Formats that ImageIO decodes once it has read their header, unless the file is damaged: `isReadable()`
    /// tells later. Others (such as the RAW files of an unsupported camera) are decoded at once, so that an
    /// unreadable photo is left out of the batch from the start.
    private static let lazyTypes: Set<String> = [
        UTType.jpeg.identifier, UTType.heic.identifier, UTType.heif.identifier, UTType.png.identifier
    ]

    /// `nil` when the data is not a readable image or cannot be written.
    init?(data: Data, source: CGImageSource, maxPixelSize: Int) {
        guard let rawSize = ImageMetadata.pixelSize(from: source) else { return nil }
        let file = Self.directory.appendingPathComponent(UUID().uuidString)
        guard (try? data.write(to: file)) != nil else { return nil }
        url = file
        self.maxPixelSize = maxPixelSize
        let expected = ImageMetadata.clampedSize(rawSize, maxPixelSize: maxPixelSize)
        let type = CGImageSourceGetType(source) as String? ?? ""
        needsCheck = Self.lazyTypes.contains(type)
        if needsCheck, abs(expected.width - expected.height) > 2 {
            pixelSize = expected
        } else {
            guard let image = ImageMetadata.decodeThumbnail(from: source, maxPixelSize: maxPixelSize) else {
                try? FileManager.default.removeItem(at: file)
                return nil
            }
            pixelSize = image.size
        }
    }

    deinit {
        Self.decoded.removeObject(forKey: url as NSURL)
        try? FileManager.default.removeItem(at: url)
    }

    /// The decoded photo, from the cache when it is there. Slow otherwise: call it off the main thread.
    func image() -> UIImage? {
        decodeLock.withLock {
            if let hit = Self.decoded.object(forKey: url as NSURL) { return hit }
            guard let image = ImageMetadata.decodeThumbnail(at: url, maxPixelSize: maxPixelSize) else { return nil }
            let cost = image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0
            Self.decoded.setObject(image, forKey: url as NSURL, cost: cost)
            return image
        }
    }

    /// Whether the photo has anything to print. Slow: call it off the main thread.
    /// ImageIO seldom reports damaged pixels: it returns an image that draws nothing. A small decoding is
    /// enough to see that a photo is sound; only a suspect one is decoded as it would be printed, because a
    /// file cut short can still give a part of the photo at that size.
    func isReadable() -> Bool {
        guard needsCheck else { return true }
        return [512, maxPixelSize].contains { size in
            autoreleasepool {
                let image = ImageMetadata.decodeThumbnail(at: url, maxPixelSize: size)?.cgImage
                return image.map(ImageMetadata.hasContent) ?? false
            }
        }
    }
}
