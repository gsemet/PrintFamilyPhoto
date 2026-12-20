import Photos

/// Holds a lazy `PHFetchResult` for either the whole library or one collection, plus Select mode state.
@MainActor
final class PhotoGridModel: ObservableObject {
    @Published private(set) var fetchResult: PHFetchResult<PHAsset>?
    @Published var selection = PhotoSelection()
    private let collection: PHAssetCollection?

    init(collection: PHAssetCollection? = nil) {
        self.collection = collection
        reload()
    }

    func reload() {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        if let collection {
            options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
            fetchResult = PHAsset.fetchAssets(in: collection, options: options)
        } else {
            fetchResult = PHAsset.fetchAssets(with: .image, options: options)
        }
    }

    /// Resolves only the selected photos, in the order they were picked (O(k), never enumerates the library).
    var selectedItems: [PhotoItem] {
        guard !selection.ids.isEmpty else { return [] }
        let fetched = PHAsset.fetchAssets(withLocalIdentifiers: selection.ids, options: nil)
        var byID: [String: PHAsset] = [:]
        byID.reserveCapacity(fetched.count)
        fetched.enumerateObjects { asset, _, _ in byID[asset.localIdentifier] = asset }
        return selection.ids.compactMap { id in byID[id].map(PhotoItem.init(asset:)) }
    }
}
