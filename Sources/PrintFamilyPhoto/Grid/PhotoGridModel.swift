import Photos

/// Loads the whole library, oldest first, and owns the Select mode state.
@MainActor
final class PhotoGridModel: ObservableObject {
    @Published private(set) var items: [PhotoItem] = []
    @Published var selection = PhotoSelection()

    init() {
        reload()
    }

    func reload() {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        let result = PHAsset.fetchAssets(with: .image, options: options)
        var loaded: [PhotoItem] = []
        loaded.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in loaded.append(PhotoItem(asset: asset)) }
        items = loaded
    }

    /// The selected photos in the order they were picked.
    var selectedItems: [PhotoItem] {
        let byID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return selection.ids.compactMap { byID[$0] }
    }
}
