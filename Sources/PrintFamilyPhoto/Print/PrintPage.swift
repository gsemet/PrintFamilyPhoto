import Photos
import UIKit

/// One page to print: a photo and the date text under it.
struct PrintPage: Identifiable {
    let id: String
    let image: UIImage
    let dateText: String?

    /// Loads the image and the date of an asset.
    static func load(_ asset: PHAsset, locale: Locale = .current) async -> PrintPage? {
        guard let image = await PhotoImageLoader.image(for: asset, maxSide: 2400) else { return nil }
        let text = await PrintDate.text(reader: AssetCaptureDateReader(asset: asset),
                                        creation: asset.creationDate, locale: locale)
        return PrintPage(id: asset.localIdentifier, image: image, dateText: text)
    }
}
