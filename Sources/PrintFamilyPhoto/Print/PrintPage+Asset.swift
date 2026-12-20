import Photos

extension PrintPage {
    /// Loads the downsampled image and EXIF capture date of a library asset in a single read.
    static func load(_ asset: PHAsset, locale: Locale = .current) async -> PrintPage? {
        guard let loaded = await PhotoImageLoader.loadImageAndCaptureDate(for: asset, maxSide: 2400) else {
            return nil
        }
        let resolvedDate = PrintDate.chosen(capture: loaded.captureDate, creation: asset.creationDate)
        return PrintPage(id: asset.localIdentifier, image: loaded.image, date: resolvedDate, locale: locale)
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
