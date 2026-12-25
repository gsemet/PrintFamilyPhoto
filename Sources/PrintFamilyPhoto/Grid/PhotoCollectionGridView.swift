import Photos
import SwiftUI
import UIKit

/// High-performance UIKit `UICollectionView` photo grid backed directly by `PHFetchResult<PHAsset>`
/// with cell reuse, per-grid `PHCachingImageManager` prefetching, and instant jump-to-bottom.
struct PhotoCollectionGridView: UIViewRepresentable {
    let fetchResult: PHFetchResult<PHAsset>?
    let selection: PhotoSelection
    /// The photo to bring into view, when it is not already.
    var revealed: PhotoInGrid?
    let onOpen: (PhotoInGrid) -> Void
    let onToggle: (String) -> Void
    let onVisibleDateChange: (String?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onOpen: onOpen, onToggle: onToggle, onVisibleDateChange: onVisibleDateChange)
    }

    func makeUIView(context: Context) -> UICollectionView {
        let collectionView = PhotoGridCollectionView(frame: .zero, collectionViewLayout: Self.makeLayout())
        collectionView.backgroundColor = .systemBackground
        collectionView.alwaysBounceVertical = true
        collectionView.register(PhotoGridCell.self, forCellWithReuseIdentifier: PhotoGridCell.reuseID)
        collectionView.dataSource = context.coordinator
        collectionView.delegate = context.coordinator
        collectionView.prefetchDataSource = context.coordinator
        collectionView.onWillLayout = { [weak coordinator = context.coordinator] view in
            coordinator?.prepareLayout(in: view)
        }
        collectionView.onLayoutChange = { [weak coordinator = context.coordinator] view in
            coordinator?.handleLayoutChange(in: view)
        }
        return collectionView
    }

    func updateUIView(_ collectionView: UICollectionView, context: Context) {
        let coordinator = context.coordinator
        coordinator.onOpen = onOpen
        coordinator.onToggle = onToggle
        coordinator.onVisibleDateChange = onVisibleDateChange

        let resultChanged = coordinator.fetchResult !== fetchResult
        let selectionChanged = coordinator.selection != selection
        coordinator.selection = selection

        if resultChanged {
            coordinator.loader.stopCachingAll()
            coordinator.fetchResult = fetchResult
            coordinator.hasScrolledToBottom = false
            coordinator.startsAtBottom = false
            collectionView.reloadData()
            coordinator.scheduleScrollToBottom(in: collectionView)
        } else if selectionChanged {
            coordinator.updateVisibleSelection(in: collectionView)
        }
        if coordinator.revealed != revealed {
            coordinator.revealed = revealed
            coordinator.scrollToRevealed(in: collectionView)
        }
    }

    /// Adaptive square grid column count matching stock Photos across iPhone, iPhone Duo, and iPad.
    nonisolated static func columnCount(for width: CGFloat) -> Int {
        switch width {
        case ..<500: return 3
        case 500..<680: return 4
        case 680..<900: return 5
        case 900..<1150: return 6
        default: return 7
        }
    }

    /// Adaptive compositional square grid that reflows seamlessly on rotation, Duo fold/unfold, and iPad Split View.
    static func makeLayout() -> UICollectionViewCompositionalLayout {
        UICollectionViewCompositionalLayout { _, environment in
            let columns = columnCount(for: environment.container.effectiveContentSize.width)
            let fraction = 1.0 / CGFloat(columns)
            let itemSize = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(fraction),
                heightDimension: .fractionalWidth(fraction)
            )
            let item = NSCollectionLayoutItem(layoutSize: itemSize)
            let groupSize = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1.0),
                heightDimension: .fractionalWidth(fraction)
            )
            let group = NSCollectionLayoutGroup.horizontal(layoutSize: groupSize, subitems: [item])
            group.interItemSpacing = .fixed(1)
            let section = NSCollectionLayoutSection(group: group)
            section.interGroupSpacing = 1
            return section
        }
    }

    /// The first photo on screen. `indexPathsForVisibleItems` is not used: from a jump until the next layout,
    /// it can still list every photo between the old and the new position.
    static func topVisibleItem(in collectionView: UICollectionView) -> Int? {
        let visible = collectionView.bounds.inset(by: collectionView.adjustedContentInset)
        return collectionView.collectionViewLayout.layoutAttributesForElements(in: visible)?
            .filter { $0.frame.intersects(visible) }
            .map(\.indexPath.item)
            .min()
    }

    @MainActor
    final class Coordinator: NSObject, UICollectionViewDataSource, UICollectionViewDelegate,
                             UICollectionViewDataSourcePrefetching {
        let loader = ThumbnailLoader()
        var fetchResult: PHFetchResult<PHAsset>?
        var selection = PhotoSelection()
        var revealed: PhotoInGrid?
        var onOpen: (PhotoInGrid) -> Void
        var onToggle: (String) -> Void
        var onVisibleDateChange: (String?) -> Void
        var hasScrolledToBottom = false
        /// True once a new fetch result has been positioned at its end, before or after its first cells.
        var startsAtBottom = false
        private var lastWidth: CGFloat = 0
        private var lastScale: CGFloat = 0
        private var thumbnailPixelSide: CGFloat = 360
        private var lastDateLabel: String?
        private var isPositioning = false

        init(
            onOpen: @escaping (PhotoInGrid) -> Void,
            onToggle: @escaping (String) -> Void,
            onVisibleDateChange: @escaping (String?) -> Void
        ) {
            self.onOpen = onOpen
            self.onToggle = onToggle
            self.onVisibleDateChange = onVisibleDateChange
        }

        /// Runs before cells are created: sets the thumbnail size, and starts a new grid at its newest photos
        /// so that it does not create and load a first screen of the oldest ones.
        func prepareLayout(in collectionView: UICollectionView) {
            updateThumbnailSize(in: collectionView)
            guard !startsAtBottom, lastWidth > 0, collectionView.bounds.height > 0,
                  let count = fetchResult?.count, count > 0 else { return }
            let insets = collectionView.adjustedContentInset
            let contentHeight = collectionView.collectionViewLayout.collectionViewContentSize.height
            let bottom = contentHeight + insets.bottom - collectionView.bounds.height
            guard bottom > -insets.top else { return }
            // SwiftUI is updating: the date label is published by `scheduleScrollToBottom`, not from here.
            startsAtBottom = true
            isPositioning = true
            collectionView.contentOffset.y = bottom
            isPositioning = false
        }

        func handleLayoutChange(in collectionView: UICollectionView) {
            updateThumbnailSize(in: collectionView)
            guard lastWidth > 0 else { return }
            scheduleScrollToBottom(in: collectionView)
        }

        private func updateThumbnailSize(in collectionView: UICollectionView) {
            let width = collectionView.bounds.width
            let scale = collectionView.traitCollection.displayScale
            guard width > 0 else { return }
            let resolvedScale = scale > 0 ? scale : 2
            if abs(width - lastWidth) > 0.5 || abs(resolvedScale - lastScale) > 0.01 {
                lastWidth = width
                lastScale = resolvedScale
                let columns = CGFloat(PhotoCollectionGridView.columnCount(for: width))
                thumbnailPixelSide = ((width - (columns - 1)) / columns) * resolvedScale
            }
        }

        func scheduleScrollToBottom(in collectionView: UICollectionView) {
            guard !hasScrolledToBottom,
                  let count = fetchResult?.count, count > 0,
                  collectionView.bounds.height > 0,
                  lastWidth > 0 else { return }
            hasScrolledToBottom = true
            let lastIndex = IndexPath(item: count - 1, section: 0)
            DispatchQueue.main.async { [weak self, weak collectionView] in
                guard let self, let collectionView,
                      collectionView.numberOfItems(inSection: 0) > lastIndex.item else { return }
                self.startsAtBottom = true
                collectionView.scrollToItem(at: lastIndex, at: .bottom, animated: false)
                self.updateVisibleDate(in: collectionView)
            }
        }

        /// Centres the photo last seen in full screen, so that going back shows it. The grid stays where it is
        /// when that photo is already entirely visible.
        func scrollToRevealed(in collectionView: UICollectionView) {
            guard revealed != nil else { return }
            // SwiftUI is updating: scrolling publishes the date label, so it waits for the next turn.
            DispatchQueue.main.async { [weak self, weak collectionView] in
                guard let self, let collectionView, let fetchResult, let index = revealed?.index(in: fetchResult),
                      index < collectionView.numberOfItems(inSection: 0) else { return }
                let indexPath = IndexPath(item: index, section: 0)
                let visible = collectionView.bounds.inset(by: collectionView.adjustedContentInset)
                let cell = collectionView.layoutAttributesForItem(at: indexPath)
                if let cell, visible.contains(cell.frame) { return }
                collectionView.scrollToItem(at: indexPath, at: .centeredVertically, animated: false)
            }
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            guard !isPositioning, let collectionView = scrollView as? UICollectionView else { return }
            updateVisibleDate(in: collectionView)
        }

        private func updateVisibleDate(in collectionView: UICollectionView) {
            guard let fetchResult, fetchResult.count > 0 else {
                publishDateLabel(nil)
                return
            }
            let anchorIndex = PhotoCollectionGridView.topVisibleItem(in: collectionView) ?? fetchResult.count - 1
            guard anchorIndex < fetchResult.count,
                  let date = fetchResult.object(at: anchorIndex).creationDate else { return }
            publishDateLabel(PrintDate.monthYear(for: date))
        }

        private func publishDateLabel(_ label: String?) {
            guard label != lastDateLabel else { return }
            lastDateLabel = label
            onVisibleDateChange(label)
        }

        func updateVisibleSelection(in collectionView: UICollectionView) {
            guard let fetchResult else { return }
            for indexPath in collectionView.indexPathsForVisibleItems {
                guard indexPath.item < fetchResult.count,
                      let cell = collectionView.cellForItem(at: indexPath) as? PhotoGridCell else { continue }
                let asset = fetchResult.object(at: indexPath.item)
                let state: Bool? = selection.isSelecting ? selection.isSelected(asset.localIdentifier) : nil
                cell.applySelection(state)
            }
        }

        func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
            fetchResult?.count ?? 0
        }

        func collectionView(_ collectionView: UICollectionView,
                            cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
            let rawCell = collectionView.dequeueReusableCell(withReuseIdentifier: PhotoGridCell.reuseID, for: indexPath)
            guard let cell = rawCell as? PhotoGridCell, let fetchResult else { return rawCell }
            let asset = fetchResult.object(at: indexPath.item)
            let state: Bool? = selection.isSelecting ? selection.isSelected(asset.localIdentifier) : nil
            cell.configure(with: asset, loader: loader, pixelSide: thumbnailPixelSide, selection: state)
            return cell
        }

        func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
            guard let fetchResult, indexPath.item < fetchResult.count else { return }
            if selection.isSelecting {
                onToggle(fetchResult.object(at: indexPath.item).localIdentifier)
            } else {
                onOpen(PhotoInGrid(photos: fetchResult, index: indexPath.item))
            }
        }

        func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) {
            guard let fetchResult else { return }
            let assets = indexPaths.compactMap { $0.item < fetchResult.count ? fetchResult.object(at: $0.item) : nil }
            loader.startCaching(assets: assets, side: thumbnailPixelSide)
        }

        func collectionView(_ collectionView: UICollectionView, cancelPrefetchingForItemsAt indexPaths: [IndexPath]) {
            guard let fetchResult else { return }
            let assets = indexPaths.compactMap { $0.item < fetchResult.count ? fetchResult.object(at: $0.item) : nil }
            loader.stopCaching(assets: assets, side: thumbnailPixelSide)
        }
    }
}

/// Collection view subclass that notifies the coordinator when bounds or window scale settle.
private final class PhotoGridCollectionView: UICollectionView {
    var onWillLayout: ((UICollectionView) -> Void)?
    var onLayoutChange: ((UICollectionView) -> Void)?

    override func layoutSubviews() {
        onWillLayout?(self)
        super.layoutSubviews()
        onLayoutChange?(self)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        onLayoutChange?(self)
    }
}

/// Reusable square photo cell with zero AutoLayout overhead and synchronous cache hits.
private final class PhotoGridCell: UICollectionViewCell {
    static let reuseID = "PhotoGridCell"

    private static let checkedImage = UIImage(systemName: "checkmark.circle.fill")
    private static let uncheckedImage = UIImage(systemName: "circle")

    private let imageView = UIImageView()
    private let badgeView = UIImageView()
    private weak var activeLoader: ThumbnailLoader?
    private var requestID: PHImageRequestID = PHInvalidImageRequestID
    private var representedAssetID: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .secondarySystemBackground
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        contentView.addSubview(imageView)

        badgeView.contentMode = .scaleAspectFit
        badgeView.isHidden = true
        badgeView.layer.shadowColor = UIColor.black.cgColor
        badgeView.layer.shadowOpacity = 0.45
        badgeView.layer.shadowRadius = 1.5
        badgeView.layer.shadowOffset = .zero
        contentView.addSubview(badgeView)

        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = contentView.bounds
        let badgeSize: CGFloat = 24
        badgeView.frame = CGRect(
            x: contentView.bounds.width - badgeSize - 5,
            y: contentView.bounds.height - badgeSize - 5,
            width: badgeSize,
            height: badgeSize
        )
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        activeLoader?.cancel(requestID)
        requestID = PHInvalidImageRequestID
        representedAssetID = nil
        imageView.image = nil
        badgeView.isHidden = true
        imageView.alpha = 1
    }

    func configure(with asset: PHAsset, loader: ThumbnailLoader, pixelSide: CGFloat, selection: Bool?) {
        let assetID = asset.localIdentifier
        activeLoader = loader
        if representedAssetID != assetID {
            loader.cancel(requestID)
            requestID = PHInvalidImageRequestID
            representedAssetID = assetID
            let roundedSide = Int(pixelSide.rounded())
            if let hit = loader.cachedImage(for: asset, pixelSide: roundedSide) {
                imageView.image = hit
            } else {
                imageView.image = nil
                requestID = loader.load(asset, side: pixelSide) { [weak self] image in
                    guard let self, self.representedAssetID == assetID else { return }
                    self.imageView.image = image
                }
            }
        }
        applySelection(selection)
    }

    func applySelection(_ selection: Bool?) {
        guard let selected = selection else {
            badgeView.isHidden = true
            imageView.alpha = 1
            accessibilityLabel = NSLocalizedString("Photo", comment: "")
            accessibilityTraits = .button
            return
        }
        badgeView.isHidden = false
        if selected {
            let config = UIImage.SymbolConfiguration(paletteColors: [.white, tintColor])
            badgeView.image = Self.checkedImage?.applyingSymbolConfiguration(config)
            imageView.alpha = 0.8
            accessibilityLabel = NSLocalizedString("Selected", comment: "")
            accessibilityTraits = [.button, .selected]
        } else {
            badgeView.image = Self.uncheckedImage
            badgeView.tintColor = UIColor.white.withAlphaComponent(0.85)
            imageView.alpha = 1
            accessibilityLabel = NSLocalizedString("Photo", comment: "")
            accessibilityTraits = .button
        }
    }
}
