import Foundation
import Photos

/// Reads the EXIF `DateTimeOriginal` of a PhotoKit asset.
struct AssetCaptureDateReader: CaptureDateReading {
    let asset: PHAsset

    func captureDate() async -> Date? {
        let data: Data? = await withCheckedContinuation { continuation in
            let options = PHImageRequestOptions()
            options.isNetworkAccessAllowed = true
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, _, _, _ in
                continuation.resume(returning: data)
            }
        }
        guard let data else { return nil }
        return Self.captureDate(from: data)
    }

    static func captureDate(from data: Data, timeZone: TimeZone = .current) -> Date? {
        ImageMetadata.captureDate(from: data, timeZone: timeZone)
    }
}
