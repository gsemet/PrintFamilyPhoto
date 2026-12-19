import Photos
import UIKit

/// Loads thumbnails on demand through a shared `PHCachingImageManager`.
final class ThumbnailLoader {
    static let shared = ThumbnailLoader()

    private let manager = PHCachingImageManager()

    func load(_ asset: PHAsset, side: CGFloat, deliver: @escaping (UIImage) -> Void) -> PHImageRequestID {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        return manager.requestImage(for: asset, targetSize: CGSize(width: side, height: side),
                                    contentMode: .aspectFill, options: options) { image, _ in
            if let image { deliver(image) }
        }
    }

    func cancel(_ request: PHImageRequestID) {
        manager.cancelImageRequest(request)
    }
}
