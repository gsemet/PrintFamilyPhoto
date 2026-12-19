import Photos

extension PrintPage {
    /// Loads the image and the date of a library asset.
    static func load(_ asset: PHAsset, locale: Locale = .current) async -> PrintPage? {
        guard let image = await PhotoImageLoader.image(for: asset, maxSide: 2400) else { return nil }
        let text = await PrintDate.text(reader: AssetCaptureDateReader(asset: asset),
                                        creation: asset.creationDate, locale: locale)
        return PrintPage(id: asset.localIdentifier, image: image, dateText: text)
    }
}

extension PrintPreviewModel {
    /// A preview of library photos.
    convenience init(assets: [PHAsset]) {
        self.init {
            var loaded: [PrintPage] = []
            for asset in assets {
                if let page = await PrintPage.load(asset) { loaded.append(page) }
            }
            return loaded
        }
    }
}
