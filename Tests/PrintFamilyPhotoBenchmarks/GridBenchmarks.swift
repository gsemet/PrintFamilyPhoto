import Combine
import Photos
import SwiftUI
import XCTest
@testable import PrintFamilyPhoto

/// Grid opening and scrolling on the whole library, through the real SwiftUI view.
@MainActor
final class GridBenchmarks: XCTestCase {
    private func gridView(in window: UIWindow) -> UICollectionView? {
        descendants(of: window, as: UICollectionView.self).max { $0.bounds.height < $1.bounds.height }
    }

    /// True when the newest photos are on screen and each visible cell shows an image.
    private func isFilled(_ grid: UICollectionView?) -> Bool {
        guard let grid, !grid.visibleCells.isEmpty,
              grid.contentOffset.y > 0 || grid.contentSize.height <= grid.bounds.height else { return false }
        return grid.visibleCells.allSatisfy { cell in
            descendants(of: cell, as: UIImageView.self).contains { $0.image != nil }
        }
    }

    func testOpenGrid() async throws {
        for _ in 0..<8 {
            let monitor = MainThreadMonitor()
            monitor.start()
            let start = CACurrentMediaTime()
            let window = try makeWindow(UIHostingController(rootView: PhotoGridView()))
            try await waitUntil { self.isFilled(self.gridView(in: window)) }
            BenchmarkReport.record("grid-open", "filled_ms", (CACurrentMediaTime() - start) * 1000)
            monitor.stop()
            BenchmarkReport.record("grid-open", "longest_main_block_ms", monitor.longestMS)
            window.isHidden = true
            window.rootViewController = nil
            try await Task.sleep(nanoseconds: 300_000_000)
        }
        for _ in 0..<5 {
            let start = CACurrentMediaTime()
            let model = PhotoGridModel()
            XCTAssertFalse(model.isEmpty)
            BenchmarkReport.record("grid-fetch", "fetch_ms", (CACurrentMediaTime() - start) * 1000)
        }
    }

    /// Scrolls from the newest to the oldest photo, half a screen per frame, then checks the memory.
    func testScrollGrid() async throws {
        let window = try makeWindow(UIHostingController(rootView: PhotoGridView()))
        try await waitUntil { self.isFilled(self.gridView(in: window)) }
        let grid = try XCTUnwrap(gridView(in: window))
        XCTAssertGreaterThan(grid.numberOfItems(inSection: 0), 5000)
        let before = footprintMB()
        let peak = PeakFootprint()
        for (name, step) in [("scroll-fast", 0.5), ("scroll-slow", 0.02)] {
            var costs: [Double] = []
            grid.contentOffset.y = grid.contentSize.height - grid.bounds.height
            for _ in 0..<500 where grid.contentOffset.y > 0 {
                let start = threadCPUMS()
                grid.contentOffset.y = max(0, grid.contentOffset.y - grid.bounds.height * step)
                grid.layoutIfNeeded()
                CATransaction.flush()
                costs.append(threadCPUMS() - start)
                try await Task.sleep(nanoseconds: 16_000_000)
            }
            BenchmarkReport.record(name, "frame_cpu_mean_ms", costs.reduce(0, +) / Double(costs.count))
            BenchmarkReport.record(name, "frame_cpu_p95_ms", percentile(costs, 0.95))
        }
        try await Task.sleep(nanoseconds: 2_000_000_000)
        BenchmarkReport.record("scroll", "footprint_growth_mb", footprintMB() - before)
        BenchmarkReport.record("scroll", "peak_growth_mb", peak.stop() - before)
        window.isHidden = true
    }

    func testDateLabel() {
        let dates = (0..<2000).map { Date(timeIntervalSince1970: 1_262_304_000 + Double($0) * 250_000) }
        let start = threadCPUMS()
        for date in dates { XCTAssertFalse(PrintDate.monthYear(for: date).isEmpty) }
        BenchmarkReport.record("date-label", "per_call_ms", (threadCPUMS() - start) / Double(dates.count))
    }

    func testLoadCollections() async throws {
        for index in 0..<5 {
            let model = PhotoCollectionsModel()
            let start = CACurrentMediaTime()
            model.reload()
            try await waitUntil { !model.isLoading }
            BenchmarkReport.record("collections", "load_ms", (CACurrentMediaTime() - start) * 1000)
            BenchmarkReport.record("collections", "items", Double(model.sections.reduce(0) { $0 + $1.items.count }))
            if index == 0 {
                for item in model.sections.flatMap(\.items) {
                    let cover = item.coverAsset.localIdentifier
                    BenchmarkReport.write("digest\tcollection\t\(item.title) \(item.count) \(cover)")
                }
            }
        }
    }

    /// Changes something the grid does not show (a new empty album) and counts the grid's refreshes.
    func testUnrelatedLibraryChange() async throws {
        let model = PhotoGridModel()
        var refreshes = 0
        let subscription = model.objectWillChange.sink { refreshes += 1 }
        for index in 0..<5 {
            try await PHPhotoLibrary.shared().performChanges {
                _ = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: "Unrelated \(index)")
            }
            try await Task.sleep(nanoseconds: 500_000_000)
        }
        subscription.cancel()
        BenchmarkReport.record("unrelated-change", "grid_refreshes_for_5_changes", Double(refreshes))
    }
}

/// Going from photo to photo in full screen, with the page controller's own animation.
@MainActor
final class FullScreenSwipeBenchmarks: XCTestCase {
    private func pageController(in parent: UIViewController) -> UIPageViewController? {
        parent as? UIPageViewController ?? parent.children.lazy.compactMap { self.pageController(in: $0) }.first
    }

    func testSwipeInFullScreen() async throws {
        let photos = libraryPhotos(width: 4032)
        let before = footprintMB()
        let peak = PeakFootprint()
        let view = FullScreenPhotoView(opened: PhotoInGrid(photos: photos, index: 0), onShow: { _ in },
                                       onPrint: { _ in })
        let root = UIHostingController(rootView: NavigationStack { view })
        let window = try makeWindow(root)
        try await waitUntil { self.pageController(in: root) != nil }
        let pages = try XCTUnwrap(pageController(in: root))
        try await Task.sleep(nanoseconds: 1_000_000_000)
        for _ in 1..<30 {
            let monitor = MainThreadMonitor()
            monitor.start()
            let current = try XCTUnwrap(pages.viewControllers?.first)
            let next = try XCTUnwrap(pages.dataSource?.pageViewController(pages, viewControllerAfter: current))
            await withCheckedContinuation { continuation in
                pages.setViewControllers([next], direction: .forward, animated: true) { _ in continuation.resume() }
            }
            try await Task.sleep(nanoseconds: 300_000_000)
            monitor.stop()
            BenchmarkReport.record("full-screen-swipe", "longest_main_block_ms", monitor.longestMS)
        }
        BenchmarkReport.record("full-screen-swipe", "after_30_photos_mb", footprintMB() - before)
        BenchmarkReport.record("full-screen-swipe", "peak_mb", peak.stop() - before)
        window.isHidden = true
        window.rootViewController = nil
    }
}
