import Photos

/// One photo of the library, identified by its PhotoKit local identifier.
struct PhotoItem: Identifiable, Hashable {
    let asset: PHAsset
    var id: String { asset.localIdentifier }
}
