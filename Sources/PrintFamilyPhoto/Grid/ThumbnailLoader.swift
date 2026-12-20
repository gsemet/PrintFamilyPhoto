import Photos
import UIKit

/// Loads and caches thumbnails using a `PHCachingImageManager` and bounded in-memory `NSCache`.
/// Each grid can hold its own instance so clearing prefetch in one screen does not evict another.
@MainActor
final class ThumbnailLoader {
    static let shared = ThumbnailLoader()

    private let manager: PHCachingImageManager = {
        let caching = PHCachingImageManager()
        caching.allowsCachingHighQualityImages = false
        return caching
    }()

    private let memoryCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 450
        cache.totalCostLimit = 90 * 1024 * 1024
        return cache
    }()

    private let requestOptions: PHImageRequestOptions = {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        return options
    }()

    func cachedImage(for asset: PHAsset, pixelSide: Int) -> UIImage? {
        memoryCache.object(forKey: cacheKey(for: asset, pixelSide: pixelSide))
    }

    func load(_ asset: PHAsset, side: CGFloat, deliver: @escaping @MainActor (UIImage) -> Void) -> PHImageRequestID {
        let pixelSide = Int(side.rounded())
        let key = cacheKey(for: asset, pixelSide: pixelSide)
        if let hit = memoryCache.object(forKey: key) {
            deliver(hit)
            return PHInvalidImageRequestID
        }
        let targetSize = CGSize(width: side, height: side)
        return manager.requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: .aspectFill,
            options: requestOptions
        ) { [weak self] image, info in
            guard let image else { return }
            let degraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
            let apply = { @MainActor [weak self] in
                guard let self else { return }
                if degraded, self.memoryCache.object(forKey: key) != nil {
                    return
                }
                if !degraded {
                    let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
                    self.memoryCache.setObject(image, forKey: key, cost: cost)
                }
                deliver(image)
            }
            if Thread.isMainThread {
                MainActor.assumeIsolated { apply() }
            } else {
                DispatchQueue.main.async { apply() }
            }
        }
    }

    func startCaching(assets: [PHAsset], side: CGFloat) {
        guard !assets.isEmpty else { return }
        manager.startCachingImages(
            for: assets,
            targetSize: CGSize(width: side, height: side),
            contentMode: .aspectFill,
            options: requestOptions
        )
    }

    func stopCaching(assets: [PHAsset], side: CGFloat) {
        guard !assets.isEmpty else { return }
        manager.stopCachingImages(
            for: assets,
            targetSize: CGSize(width: side, height: side),
            contentMode: .aspectFill,
            options: requestOptions
        )
    }

    func stopCachingAll() {
        manager.stopCachingImagesForAllAssets()
    }

    func cancel(_ request: PHImageRequestID) {
        guard request != PHInvalidImageRequestID else { return }
        manager.cancelImageRequest(request)
    }

    private func cacheKey(for asset: PHAsset, pixelSide: Int) -> NSString {
        "\(asset.localIdentifier)#\(pixelSide)" as NSString
    }
}
