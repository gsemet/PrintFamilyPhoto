import Foundation
import os
import Photos
import UIKit

/// Reads a photo's original data from PhotoKit, with task-cancellation support and double-resume protection.
/// PhotoKit calls back on the main thread: decoding happens after the `await`, on a background thread.
enum PhotoImageLoader {
    /// Loads a display image (longest side <= `maxSide`) sized for full-screen viewing.
    static func image(for asset: PHAsset, maxSide: CGFloat) async -> UIImage? {
        guard let data = await originalData(for: asset), !Task.isCancelled else { return nil }
        guard let image = decode(data, maxSide: maxSide), !Task.isCancelled else { return nil }
        // ImageIO leaves the pixels of a HEIC to be decoded when they are first shown, on the main thread.
        return await image.byPreparingForDisplay() ?? image
    }

    /// The current version of the photo, still compressed.
    static func originalData(for asset: PHAsset) async -> Data? {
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
                    continuation.resume(returning: data)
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

    private static func decode(_ data: Data, maxSide: CGFloat) -> UIImage? {
        autoreleasepool {
            CGImageSourceCreateWithData(data as CFData, nil).flatMap {
                ImageMetadata.decodeThumbnail(from: $0, maxPixelSize: Int(maxSide))
            }
        }
    }
}
