import Foundation
import os
import Photos
import UIKit

/// Loads a photo's downsampled image and EXIF capture date in a single PhotoKit read,
/// with task-cancellation support and double-resume protection.
enum PhotoImageLoader {
    /// Returns the downsampled image (longest side <= `maxSide`) and its EXIF capture date if present.
    static func loadImageAndCaptureDate(
        for asset: PHAsset,
        maxSide: CGFloat,
        timeZone: TimeZone = .current
    ) async -> (image: UIImage, captureDate: Date?)? {
        let state = OSAllocatedUnfairLock(initialState: (requestID: PHInvalidImageRequestID, resumed: false))
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let options = PHImageRequestOptions()
                options.isNetworkAccessAllowed = true
                options.deliveryMode = .highQualityFormat
                let reqID = PHImageManager.default().requestImageDataAndOrientation(
                    for: asset,
                    options: options
                ) { data, _, _, _ in
                    let shouldResume = state.withLock { box -> Bool in
                        guard !box.resumed else { return false }
                        box.resumed = true
                        return true
                    }
                    guard shouldResume else { return }
                    let result: (UIImage, Date?)? = autoreleasepool {
                        guard let data,
                              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
                        let thumbOptions: [CFString: Any] = [
                            kCGImageSourceCreateThumbnailFromImageAlways: true,
                            kCGImageSourceCreateThumbnailWithTransform: true,
                            kCGImageSourceShouldCacheImmediately: true,
                            kCGImageSourceThumbnailMaxPixelSize: Int(maxSide)
                        ]
                        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(
                            source, 0, thumbOptions as CFDictionary
                        ) else { return nil }
                        let capture = ImageMetadata.captureDate(from: source, timeZone: timeZone)
                        return (UIImage(cgImage: cgImage), capture)
                    }
                    continuation.resume(returning: result)
                }
                state.withLock { $0.requestID = reqID }
                if Task.isCancelled {
                    PHImageManager.default().cancelImageRequest(reqID)
                }
            }
        } onCancel: {
            let reqID = state.withLock { $0.requestID }
            if reqID != PHInvalidImageRequestID {
                PHImageManager.default().cancelImageRequest(reqID)
            }
        }
    }

    /// Loads a display image sized for full-screen viewing.
    static func image(for asset: PHAsset, maxSide: CGFloat) async -> UIImage? {
        await loadImageAndCaptureDate(for: asset, maxSide: maxSide)?.image
    }
}
