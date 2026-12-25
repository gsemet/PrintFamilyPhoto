import UIKit
import XCTest
@testable import PrintFamilyPhoto

/// The date label names the first photo on screen, also right after the grid jumps to its newest photos.
@MainActor
final class PhotoGridDateTests: XCTestCase {
    private final class Photos: NSObject, UICollectionViewDataSource {
        func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { 60 }

        func collectionView(_ collectionView: UICollectionView,
                            cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
            collectionView.dequeueReusableCell(withReuseIdentifier: "photo", for: indexPath)
        }
    }

    func testTopPhotoIsRightBeforeTheLayoutThatFollowsAJump() {
        // iPad 13-inch portrait: 6 columns, 10 rows of about 172 points, 8 of them at least partly on screen.
        let grid = UICollectionView(frame: CGRect(x: 0, y: 0, width: 1032, height: 1270),
                                    collectionViewLayout: PhotoCollectionGridView.makeLayout())
        let photos = Photos()
        grid.register(UICollectionViewCell.self, forCellWithReuseIdentifier: "photo")
        grid.dataSource = photos
        grid.layoutIfNeeded()
        XCTAssertEqual(PhotoCollectionGridView.topVisibleItem(in: grid), 0)

        grid.scrollToItem(at: IndexPath(item: 59, section: 0), at: .bottom, animated: false)
        XCTAssertEqual(PhotoCollectionGridView.topVisibleItem(in: grid), 12)

        grid.layoutIfNeeded()
        XCTAssertEqual(PhotoCollectionGridView.topVisibleItem(in: grid), 12)
    }
}
