@preconcurrency import Photos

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
            let loaded = await Self.loadSections()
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

    nonisolated private static func loadSections() async -> [PhotoCollectionSection<PhotoCollectionItem>] {
        let smartCollections = smartSubtypes.flatMap { collections(type: .smartAlbum, subtype: $0) }
        let albums = collections(type: .album, subtype: .any)
        let items = await items(for: smartCollections + albums)
        let smart = deduplicated(items.prefix(smartCollections.count).compactMap { $0 })
        let allAlbums = items.dropFirst(smartCollections.count).compactMap { $0 }
        let shared = deduplicated(allAlbums.filter { $0.collection.assetCollectionSubtype == .albumCloudShared })
        let user = deduplicated(allAlbums.filter { $0.collection.assetCollectionSubtype != .albumCloudShared })
        return PhotoCollectionCatalog.buildSections(smart: smart, shared: shared, user: user) { $0.count }
    }

    nonisolated private static func deduplicated(_ items: [PhotoCollectionItem]) -> [PhotoCollectionItem] {
        var seen = Set<String>()
        return items.filter { seen.insert($0.id).inserted }
    }

    nonisolated private static func collections(type: PHAssetCollectionType,
                                                subtype: PHAssetCollectionSubtype) -> [PHAssetCollection] {
        let result = PHAssetCollection.fetchAssetCollections(with: type, subtype: subtype, options: nil)
        return result.objects(at: IndexSet(integersIn: 0..<result.count))
    }

    /// Reads the count and cover of each collection on a few threads, in the given order (`nil` when empty).
    /// Stops early when the task is cancelled, since each library change starts a new load.
    nonisolated private static func items(for collections: [PHAssetCollection]) async -> [PhotoCollectionItem?] {
        let workers = 3
        return await withTaskGroup(of: [(Int, PhotoCollectionItem)].self) { group in
            for worker in 0..<workers {
                group.addTask {
                    var found: [(Int, PhotoCollectionItem)] = []
                    for index in stride(from: worker, to: collections.count, by: workers) {
                        if Task.isCancelled { break }
                        if let item = item(for: collections[index]) { found.append((index, item)) }
                    }
                    return found
                }
            }
            var items = [PhotoCollectionItem?](repeating: nil, count: collections.count)
            for await found in group {
                for (index, item) in found { items[index] = item }
            }
            return items
        }
    }

    nonisolated private static func item(for collection: PHAssetCollection) -> PhotoCollectionItem? {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        let assets = PHAsset.fetchAssets(in: collection, options: options)
        guard assets.count > 0, let cover = assets.lastObject else { return nil }
        let title = collection.localizedTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackTitle = NSLocalizedString("Album", comment: "")
        let displayTitle = (title?.isEmpty == false) ? (title ?? fallbackTitle) : fallbackTitle
        return PhotoCollectionItem(
            id: collection.localIdentifier,
            title: displayTitle,
            count: assets.count,
            coverAsset: cover,
            collection: collection
        )
    }
}
