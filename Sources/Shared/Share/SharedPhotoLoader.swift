import Foundation
import ImageIO
import os
import UIKit
import UniformTypeIdentifiers

/// Turns images received from a share sheet into disk-backed lazy `PrintPage` values.
/// Images stay compressed on disk and are decoded one page at a time so even 20 photos stay well
/// below the iOS Share Extension Jetsam memory limit (~120 MB).
enum SharedPhotoLoader {
    /// Longest side, in pixels, decoded on demand for each page.
    static let maxPixelSize = 2400

    /// Scales on-demand decode resolution for larger batches so peak memory stays conservative.
    static func targetPixelSize(forCount count: Int) -> Int {
        switch count {
        case ...6: return maxPixelSize
        case 7...12: return 1600
        default: return 1200
        }
    }

    /// Creates a dedicated temporary directory for one share session.
    static func makeStagingDirectory() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("pfp-share-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Removes a staging directory and all copied shared files.
    static func removeStagingDirectory(_ directory: URL) {
        try? FileManager.default.removeItem(at: directory)
    }

    /// Builds a lazy disk-backed page from an image file without decoding its pixel buffer into RAM.
    /// Date priority: EXIF capture date, else file creation date, else no date.
    static func page(
        fileURL: URL,
        maxPixelSize: Int = maxPixelSize,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> PrintPage? {
        autoreleasepool {
            guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
                  let rawSize = ImageMetadata.pixelSize(from: source) else { return nil }
            let clamped = ImageMetadata.clampedSize(rawSize, maxPixelSize: maxPixelSize)
            let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
            let capture = ImageMetadata.captureDate(from: source, timeZone: timeZone)
            let creation = attributes?[.creationDate] as? Date
            let resolved = PrintDate.chosen(capture: capture, creation: creation)
            return PrintPage(
                id: fileURL.lastPathComponent + UUID().uuidString,
                fileURL: fileURL,
                pixelSize: clamped,
                maxPixelSize: maxPixelSize,
                date: resolved,
                locale: locale,
                timeZone: timeZone
            )
        }
    }

    /// Pages for every image of the providers, in order. Items that are not readable images are skipped.
    /// Pass `stagingDirectory` and remove it with `removeStagingDirectory(_:)` when the session ends.
    @MainActor
    static func pages(
        from providers: [NSItemProvider],
        stagingDirectory: URL? = nil,
        locale: Locale = .current
    ) async -> [PrintPage] {
        let imageProviders = providers.filter {
            $0.hasItemConformingToTypeIdentifier(UTType.image.identifier)
        }
        let targetDir = stagingDirectory ?? makeStagingDirectory()
        try? FileManager.default.createDirectory(at: targetDir, withIntermediateDirectories: true)
        let pixelLimit = targetPixelSize(forCount: imageProviders.count)
        var pages: [PrintPage] = []
        pages.reserveCapacity(imageProviders.count)
        for (index, provider) in imageProviders.enumerated() {
            if Task.isCancelled { break }
            if let page = await page(
                from: provider,
                index: index,
                stagingDirectory: targetDir,
                maxPixelSize: pixelLimit,
                locale: locale
            ) {
                pages.append(page)
            }
        }
        return pages
    }

    @MainActor
    private static func page(
        from provider: NSItemProvider,
        index: Int,
        stagingDirectory: URL,
        maxPixelSize: Int,
        locale: Locale
    ) async -> PrintPage? {
        let resumed = OSAllocatedUnfairLock(initialState: false)
        return await withCheckedContinuation { continuation in
            // The source URL is deleted when the handler returns, so copy the compressed file into staging.
            _ = provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
                let shouldResume = resumed.withLock { done -> Bool in
                    guard !done else { return false }
                    done = true
                    return true
                }
                guard shouldResume else { return }
                let loaded = url.flatMap { sourceURL -> PrintPage? in
                    let staged = copyToStaging(sourceURL, index: index, directory: stagingDirectory)
                    guard let staged else { return nil }
                    // Preserve original creation date before constructing the lazy page.
                    let attrs = try? FileManager.default.attributesOfItem(atPath: sourceURL.path)
                    if let creation = attrs?[.creationDate] {
                        try? FileManager.default.setAttributes([.creationDate: creation], ofItemAtPath: staged.path)
                    }
                    guard let page = page(fileURL: staged, maxPixelSize: maxPixelSize, locale: locale) else {
                        try? FileManager.default.removeItem(at: staged)
                        return nil
                    }
                    return page
                }
                continuation.resume(returning: loaded)
            }
        }
    }

    private static func copyToStaging(_ sourceURL: URL, index: Int, directory: URL) -> URL? {
        let ext = sourceURL.pathExtension.isEmpty ? "img" : sourceURL.pathExtension
        let destination = directory.appendingPathComponent("shared-\(index)-\(UUID().uuidString).\(ext)")
        do {
            try FileManager.default.copyItem(at: sourceURL, to: destination)
            return destination
        } catch {
            return nil
        }
    }
}
