import ImageIO
import Photos

extension PrintPage {
    /// Longest side, in pixels, of a library photo on a page.
    private static let maxPixelSize = 2400

    /// Reads a library asset and its EXIF capture date; its pixels are decoded when the page is drawn.
    static func load(_ asset: PHAsset, locale: Locale = .current) async -> PrintPage? {
        guard let data = await PhotoImageLoader.originalData(for: asset) else { return nil }
        return autoreleasepool {
            make(id: asset.localIdentifier, original: data, creation: asset.creationDate, locale: locale)
        }
    }

    static func make(id: String, original data: Data, creation: Date?, locale: Locale = .current) -> PrintPage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let date = PrintDate.chosen(capture: ImageMetadata.captureDate(from: source), creation: creation)
        if let photo = StagedPhoto(data: data, source: source, maxPixelSize: maxPixelSize) {
            return PrintPage(id: id, stagedPhoto: photo, date: date, locale: locale)
        }
        // Not staged (for example, the disk is full): keep the decoded photo in memory.
        guard let image = ImageMetadata.decodeThumbnail(from: source, maxPixelSize: maxPixelSize) else { return nil }
        return PrintPage(id: id, image: image, date: date, locale: locale)
    }
}

extension PrintPreviewModel {
    /// A preview of library photos.
    convenience init(assets: [PHAsset]) {
        self.init {
            var loaded: [PrintPage] = []
            loaded.reserveCapacity(assets.count)
            for asset in assets {
                if Task.isCancelled { break }
                if let page = await PrintPage.load(asset) { loaded.append(page) }
            }
            return loaded
        }
    }
}
