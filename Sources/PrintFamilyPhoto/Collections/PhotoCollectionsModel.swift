import Photos

/// Logical grouping of Photos collections shown in the Collections tab.
enum PhotoCollectionKind: String, CaseIterable, Identifiable, Sendable {
    case smartAlbums
    case sharedAlbums
    case userAlbums

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .smartAlbums: return "Smart Albums"
        case .sharedAlbums: return "Shared Albums"
        case .userAlbums: return "My Albums"
        }
    }
}

struct PhotoCollectionSection<Item>: Identifiable {
    let kind: PhotoCollectionKind
    let items: [Item]

    var id: PhotoCollectionKind { kind }
}

extension PhotoCollectionSection: Sendable where Item: Sendable {}

enum PhotoCollectionCatalog {
    /// Builds ordered sections, dropping empty collections and empty sections.
    static func buildSections<Item>(
        smart: [Item],
        shared: [Item],
        user: [Item],
        count: (Item) -> Int
    ) -> [PhotoCollectionSection<Item>] {
        let groups: [(PhotoCollectionKind, [Item])] = [
            (.smartAlbums, smart),
            (.sharedAlbums, shared),
            (.userAlbums, user)
        ]
        return groups.compactMap { kind, raw in
            let nonEmpty = raw.filter { count($0) > 0 }
            return nonEmpty.isEmpty ? nil : PhotoCollectionSection(kind: kind, items: nonEmpty)
        }
    }
}

/// One non-empty Photos collection (smart album, shared album, or user album).
struct PhotoCollectionItem: Identifiable, Hashable, @unchecked Sendable {
    let id: String
    let title: String
    let count: Int
    let coverAsset: PHAsset
    let collection: PHAssetCollection

    static func == (lhs: PhotoCollectionItem, rhs: PhotoCollectionItem) -> Bool {
        lhs.id == rhs.id
            && lhs.title == rhs.title
            && lhs.count == rhs.count
            && lhs.coverAsset.localIdentifier == rhs.coverAsset.localIdentifier
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Loads smart albums, shared albums and user albums from PhotoKit off the main thread.
@MainActor
final class PhotoCollectionsModel: NSObject, ObservableObject, PHPhotoLibraryChangeObserver {
    @Published private(set) var sections: [PhotoCollectionSection<PhotoCollectionItem>] = []
    @Published private(set) var isLoading = true
    private var reloadTask: Task<Void, Never>?

    nonisolated private static let smartSubtypes: [PHAssetCollectionSubtype] = [
        .smartAlbumUserLibrary,
        .smartAlbumFavorites,
        .smartAlbumRecentlyAdded,
        .smartAlbumDepthEffect,
        .smartAlbumSelfPortraits,
        .smartAlbumLivePhotos,
        .smartAlbumPanoramas,
        .smartAlbumBursts,
        .smartAlbumRAW,
        .smartAlbumLongExposures,
        .smartAlbumAnimated,
        .smartAlbumScreenshots
    ]

    override init() {
        super.init()
        PHPhotoLibrary.shared().register(self)
    }

    deinit {
        PHPhotoLibrary.shared().unregisterChangeObserver(self)
    }

    func reload() {
        reloadTask?.cancel()
        reloadTask = Task.detached(priority: .userInitiated) { [weak self] in
            let loaded = Self.loadSections()
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                self?.sections = loaded
                self?.isLoading = false
            }
        }
    }

    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor [weak self] in
            self?.reload()
        }
    }

    nonisolated private static func loadSections() -> [PhotoCollectionSection<PhotoCollectionItem>] {
        let smart = deduplicated(smartSubtypes.flatMap { fetch(type: .smartAlbum, subtype: $0) })
        let allAlbums = fetch(type: .album, subtype: .any)
        let shared = deduplicated(allAlbums.filter { $0.collection.assetCollectionSubtype == .albumCloudShared })
        let user = deduplicated(allAlbums.filter { $0.collection.assetCollectionSubtype != .albumCloudShared })
        return PhotoCollectionCatalog.buildSections(smart: smart, shared: shared, user: user) { $0.count }
    }

    nonisolated private static func deduplicated(_ items: [PhotoCollectionItem]) -> [PhotoCollectionItem] {
        var seen = Set<String>()
        return items.filter { seen.insert($0.id).inserted }
    }

    nonisolated private static func fetch(type: PHAssetCollectionType,
                                          subtype: PHAssetCollectionSubtype) -> [PhotoCollectionItem] {
        let collections = PHAssetCollection.fetchAssetCollections(with: type, subtype: subtype, options: nil)
        let assetOptions = PHFetchOptions()
        assetOptions.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        assetOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]

        var items: [PhotoCollectionItem] = []
        collections.enumerateObjects { collection, _, _ in
            let assets = PHAsset.fetchAssets(in: collection, options: assetOptions)
            guard assets.count > 0, let cover = assets.lastObject else { return }
            let title = collection.localizedTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallbackTitle = NSLocalizedString("Album", comment: "")
            let displayTitle = (title?.isEmpty == false) ? (title ?? fallbackTitle) : fallbackTitle
            items.append(PhotoCollectionItem(
                id: collection.localIdentifier,
                title: displayTitle,
                count: assets.count,
                coverAsset: cover,
                collection: collection
            ))
        }
        return items
    }
}
