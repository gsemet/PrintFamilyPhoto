import Foundation
import Photos

/// The position of the full-screen view in the photos it was opened from.
struct PhotoPager: Equatable {
    let count: Int
    private(set) var index: Int

    init(count: Int, index: Int) {
        self.count = count
        self.index = min(max(index, 0), max(count - 1, 0))
    }

    /// The page `step` away from `page`, or `nil` past either end.
    func page(_ step: Int, from page: Int) -> Int? {
        let target = page + step
        return (0..<count).contains(target) ? target : nil
    }

    mutating func show(_ page: Int) {
        if (0..<count).contains(page) { index = page }
    }
}

/// One photo among those of a grid. The fetch result is the one shown when the photo was opened: PhotoKit loads
/// its photos on demand, and it does not change while the user swipes, whatever happens to the library.
struct PhotoInGrid: Hashable {
    let photos: PHFetchResult<PHAsset>
    let index: Int

    var asset: PHAsset { photos.object(at: index) }

    /// The index of the same photo in a newer fetch result of the same grid, or `nil` when it is gone.
    func index(in current: PHFetchResult<PHAsset>) -> Int? {
        if current === photos { return index }
        let found = current.index(of: asset)
        return found == NSNotFound ? nil : found
    }
}
