import Photos
import XCTest

/// Fills the simulator's photo library with the files of `BENCH_PHOTOS`, and makes `BENCH_ALBUMS` albums.
/// PhotoKit does it much faster than `simctl addmedia`. Runs only when asked, and only once per simulator.
final class PrepareLibraryTests: XCTestCase {
    func testPrepareLibrary() async throws {
        let folder = try XCTUnwrap(BenchmarkSettings.value("PHOTOS").map { URL(fileURLWithPath: $0) })
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        guard libraryPhotos().count < names.count else { return }

        let start = Date(timeIntervalSince1970: 1_262_304_000) // 2010-01-01
        for first in stride(from: 0, to: names.count, by: 250) {
            let batch = Array(names[first..<min(first + 250, names.count)].enumerated())
            try await PHPhotoLibrary.shared().performChanges {
                for (offset, name) in batch {
                    let url = folder.appendingPathComponent(name)
                    let request = PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
                    let position = Double(first + offset) / Double(names.count)
                    request?.creationDate = start.addingTimeInterval(position * 500_000_000)
                }
            }
        }
        let photos = libraryPhotos()
        let albums = BenchmarkSettings.value("ALBUMS").flatMap(Int.init) ?? 0
        for album in 0..<albums {
            let members = (0..<100).map { photos.object(at: (album * 37 + $0 * 11) % photos.count) }
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(
                    withTitle: "Bench album \(album)"
                )
                request.addAssets(members as NSArray)
            }
        }
        XCTAssertGreaterThanOrEqual(libraryPhotos().count, names.count)
    }
}
