import Foundation
import os
import Photos

/// Reads the EXIF `DateTimeOriginal` of a `PHAsset` via PhotoKit.
struct AssetCaptureDateReader: CaptureDateReading {
    let asset: PHAsset

    func captureDate() async -> Date? {
        let state = OSAllocatedUnfairLock(initialState: (requestID: PHInvalidImageRequestID, resumed: false))
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let options = PHImageRequestOptions()
                options.isNetworkAccessAllowed = true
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
                    let date: Date? = autoreleasepool {
                        data.flatMap { ImageMetadata.captureDate(from: $0) }
                    }
                    continuation.resume(returning: date)
                }
                state.withLock { $0.requestID = reqID }
            }
        } onCancel: {
            let reqID = state.withLock { $0.requestID }
            if reqID != PHInvalidImageRequestID {
                PHImageManager.default().cancelImageRequest(reqID)
            }
        }
    }
}
