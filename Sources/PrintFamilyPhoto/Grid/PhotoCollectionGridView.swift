import Photos
import SwiftUI
import UIKit

/// High-performance UIKit `UICollectionView` photo grid backed directly by `PHFetchResult<PHAsset>`
/// with cell reuse, `PHCachingImageManager` prefetching, and instant jump-to-bottom.
struct PhotoCollectionGridView: UIViewRepresentable {
    let fetchResult: PHFetchResult<PHAsset>?
    let selection: PhotoSelection
    let onOpen: (PhotoItem) -> Void
    let onToggle: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onOpen: onOpen, onToggle: onToggle)
    }

    func makeUIView(context: Context) -> UICollectionView {
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 1
        layout.minimumLineSpacing = 1

        let collectionView = PhotoGridCollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .systemBackground
        collectionView.alwaysBounceVertical = true
        collectionView.register(PhotoGridCell.self, forCellWithReuseIdentifier: PhotoGridCell.reuseID)
        collectionView.dataSource = context.coordinator
        collectionView.delegate = context.coordinator
        collectionView.prefetchDataSource = context.coordinator
        collectionView.onLayoutChange = { [weak coordinator = context.coordinator] view in
            coordinator?.handleLayoutChange(in: view)
        }
        return collectionView
    }

    func updateUIView(_ collectionView: UICollectionView, context: Context) {
        let coordinator = context.coordinator
        coordinator.onOpen = onOpen
        coordinator.onToggle = onToggle

        let resultChanged = coordinator.fetchResult !== fetchResult
        let selectionChanged = coordinator.selection != selection
        coordinator.selection = selection

        if resultChanged {
            ThumbnailLoader.shared.stopCachingAll()
            coordinator.fetchResult = fetchResult
            coordinator.hasScrolledToBottom = false
            collectionView.reloadData()
            coordinator.scrollToBottomIfNeeded(in: collectionView)
        } else if selectionChanged {
            coordinator.updateVisibleSelection(in: collectionView)
        }
    }

    final class Coordinator: NSObject, UICollectionViewDataSource, UICollectionViewDelegate,
                             UICollectionViewDataSourcePrefetching {
        var fetchResult: PHFetchResult<PHAsset>?
        var selection = PhotoSelection()
        var onOpen: (PhotoItem) -> Void
        var onToggle: (String) -> Void
        var hasScrolledToBottom = false
        private var lastWidth: CGFloat = 0
        private var thumbnailPixelSide: CGFloat = 360

        init(onOpen: @escaping (PhotoItem) -> Void, onToggle: @escaping (String) -> Void) {
            self.onOpen = onOpen
            self.onToggle = onToggle
        }

        func handleLayoutChange(in collectionView: UICollectionView) {
            let width = collectionView.bounds.width
            guard width > 0 else { return }
            if abs(width - lastWidth) > 0.5 {
                lastWidth = width
                let cellSide = floor((width - 2) / 3)
                if let flow = collectionView.collectionViewLayout as? UICollectionViewFlowLayout {
                    flow.itemSize = CGSize(width: cellSide, height: cellSide)
                }
                let scale = collectionView.window?.screen.scale ?? 3
                thumbnailPixelSide = cellSide * scale
            }
            scrollToBottomIfNeeded(in: collectionView)
        }

        func scrollToBottomIfNeeded(in collectionView: UICollectionView) {
            guard !hasScrolledToBottom,
                  let count = fetchResult?.count, count > 0,
                  collectionView.bounds.height > 0,
                  lastWidth > 0 else { return }
            hasScrolledToBottom = true
            collectionView.layoutIfNeeded()
            let lastIndex = IndexPath(item: count - 1, section: 0)
            collectionView.scrollToItem(at: lastIndex, at: .bottom, animated: false)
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
            cell.configure(with: asset, pixelSide: thumbnailPixelSide, selection: state)
            return cell
        }

        func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
            guard let fetchResult, indexPath.item < fetchResult.count else { return }
            let asset = fetchResult.object(at: indexPath.item)
            if selection.isSelecting {
                onToggle(asset.localIdentifier)
            } else {
                onOpen(PhotoItem(asset: asset))
            }
        }

        func collectionView(_ collectionView: UICollectionView, prefetchItemsAt indexPaths: [IndexPath]) {
            guard let fetchResult else { return }
            let assets = indexPaths.compactMap { $0.item < fetchResult.count ? fetchResult.object(at: $0.item) : nil }
            ThumbnailLoader.shared.startCaching(assets: assets, side: thumbnailPixelSide)
        }

        func collectionView(_ collectionView: UICollectionView, cancelPrefetchingForItemsAt indexPaths: [IndexPath]) {
            guard let fetchResult else { return }
            let assets = indexPaths.compactMap { $0.item < fetchResult.count ? fetchResult.object(at: $0.item) : nil }
            ThumbnailLoader.shared.stopCaching(assets: assets, side: thumbnailPixelSide)
        }
    }
}

/// Collection view subclass that notifies the coordinator when its bounds settle so item size and
/// initial scroll-to-bottom run with zero layout stutter.
private final class PhotoGridCollectionView: UICollectionView {
    var onLayoutChange: ((UICollectionView) -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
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
        ThumbnailLoader.shared.cancel(requestID)
        requestID = PHInvalidImageRequestID
        representedAssetID = nil
        imageView.image = nil
        badgeView.isHidden = true
        imageView.alpha = 1
    }

    func configure(with asset: PHAsset, pixelSide: CGFloat, selection: Bool?) {
        let assetID = asset.localIdentifier
        if representedAssetID != assetID {
            ThumbnailLoader.shared.cancel(requestID)
            requestID = PHInvalidImageRequestID
            representedAssetID = assetID
            let roundedSide = Int(pixelSide.rounded())
            if let hit = ThumbnailLoader.shared.cachedImage(for: asset, pixelSide: roundedSide) {
                imageView.image = hit
            } else {
                imageView.image = nil
                requestID = ThumbnailLoader.shared.load(asset, side: pixelSide) { [weak self] image in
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
            accessibilityLabel = nil
            accessibilityTraits = .button
            return
        }
        badgeView.isHidden = false
        if selected {
            let config = UIImage.SymbolConfiguration(paletteColors: [.white, tintColor])
            badgeView.image = Self.checkedImage?.applyingSymbolConfiguration(config)
            imageView.alpha = 0.8
            accessibilityLabel = "Selected"
            accessibilityTraits = [.button, .selected]
        } else {
            badgeView.image = Self.uncheckedImage
            badgeView.tintColor = UIColor.white.withAlphaComponent(0.85)
            imageView.alpha = 1
            accessibilityLabel = "Circle"
            accessibilityTraits = .button
        }
    }
}
