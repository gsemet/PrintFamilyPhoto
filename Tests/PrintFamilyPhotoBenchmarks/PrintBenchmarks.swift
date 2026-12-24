import CryptoKit
import Photos
import SwiftUI
import XCTest
@testable import PrintFamilyPhoto

/// Full-screen loading, print preparation, page rendering and the share extension's loader.
@MainActor
final class PrintBenchmarks: XCTestCase {
    private func settle() async throws { try await Task.sleep(nanoseconds: 500_000_000) }

    func testFullScreenLoad() async throws {
        let photos = largePhotos(12)
        XCTAssertEqual(photos.count, 12)
        for photo in photos {
            let monitor = MainThreadMonitor()
            monitor.start()
            let start = CACurrentMediaTime()
            let image = await PhotoImageLoader.image(for: photo, maxSide: 2048)
            BenchmarkReport.record("full-screen", "load_ms", (CACurrentMediaTime() - start) * 1000)
            XCTAssertNotNil(image)
            try await Task.sleep(nanoseconds: 50_000_000)
            monitor.stop()
            BenchmarkReport.record("full-screen", "longest_main_block_ms", monitor.longestMS)
        }
    }

    /// Prepares print batches as the app does, keeping every page as the preview does.
    func testPreparePrintBatch() async throws {
        for count in [4, 40] {
            let photos = largePhotos(count)
            XCTAssertEqual(photos.count, count)
            for _ in 0..<3 {
                try await settle()
                let before = footprintMB()
                let peak = PeakFootprint()
                let monitor = MainThreadMonitor()
                monitor.start()
                let start = CACurrentMediaTime()
                let model = PrintPreviewModel(assets: photos)
                await model.load()
                let elapsed = (CACurrentMediaTime() - start) * 1000
                XCTAssertEqual(model.pages.count, count)
                try await settle()
                monitor.stop()
                let name = "print-batch-\(count)"
                BenchmarkReport.record(name, "load_ms", elapsed)
                BenchmarkReport.record(name, "main_busy_ms", monitor.busyMS)
                BenchmarkReport.record(name, "longest_main_block_ms", monitor.longestMS)
                BenchmarkReport.record(name, "peak_mb", peak.stop() - before)
            }
        }
    }

    /// Draws a prepared batch as the print sheet does: every page in order at print resolution.
    func testDrawPreparedPages() async throws {
        for count in [4, 20, 40] {
            let before = footprintMB()
            let model = PrintPreviewModel(assets: largePhotos(count))
            await model.load()
            let size = PaperFormat.tenByFifteen.size(for: model.pages[0].imageSize)
            let format = UIGraphicsImageRendererFormat()
            format.scale = PrintPageDrawer.printScale
            for pass in 1...2 {
                let start = CACurrentMediaTime()
                let renderer = PrintPageRenderer(pages: model.pages)
                // UIKit sets the paper only for a real print job; key-value coding is the way to set it here.
                renderer.setValue(CGRect(origin: .zero, size: size), forKey: "paperRect")
                for index in model.pages.indices {
                    _ = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                        renderer.drawPage(at: index, in: renderer.paperRect)
                    }
                }
                BenchmarkReport.record("draw-\(count)-pages", "pass\(pass)_per_page_ms",
                                       (CACurrentMediaTime() - start) * 1000 / Double(count))
            }
            BenchmarkReport.record("draw-\(count)-pages", "retained_mb", footprintMB() - before)
            withExtendedLifetime(model) {}
        }
    }

    /// Swipes through every page of the real preview screen and measures what stays in memory.
    func testSwipeThroughPreview() async throws {
        let photos = largePhotos(40)
        try await settle()
        let before = footprintMB()
        let peak = PeakFootprint()
        let preview = PrintPreviewView(model: PrintPreviewModel(assets: photos))
        let window = try makeWindow(UIHostingController(rootView: preview))
        var pager: UIScrollView?
        try await waitUntil {
            pager = descendants(of: window, as: UIScrollView.self).first {
                $0.isPagingEnabled || $0.contentSize.width > $0.bounds.width * 20
            }
            return (pager?.contentSize.width ?? 0) > 0
        }
        let scroll = try XCTUnwrap(pager)
        BenchmarkReport.record("preview-swipe", "loaded_mb", footprintMB() - before)
        let width = scroll.bounds.width
        for index in 0..<Int(scroll.contentSize.width / width) {
            scroll.setContentOffset(CGPoint(x: CGFloat(index) * width, y: scroll.contentOffset.y), animated: false)
            try await Task.sleep(nanoseconds: 250_000_000)
        }
        BenchmarkReport.record("preview-swipe", "after_all_pages_mb", footprintMB() - before)
        BenchmarkReport.record("preview-swipe", "peak_mb", peak.stop() - before)
        window.isHidden = true
        window.rootViewController = nil
    }

    /// Looks for damaged photos in a batch: the longest that an immediate tap on Print waits.
    func testCheckBatch() async throws {
        for count in [4, 20, 40] {
            for _ in 0..<3 {
                let model = PrintPreviewModel(assets: largePhotos(count))
                await model.load()
                try await settle()
                let monitor = MainThreadMonitor()
                monitor.start()
                let start = CACurrentMediaTime()
                await model.removeUnreadablePages()
                BenchmarkReport.record("check-\(count)", "ms", (CACurrentMediaTime() - start) * 1000)
                monitor.stop()
                BenchmarkReport.record("check-\(count)", "longest_main_block_ms", monitor.longestMS)
                XCTAssertEqual(model.pages.count, count)
            }
        }
    }

    /// From tapping Print to the first page being drawn for the screen, at the batch sizes people use.
    func testFirstPreviewPage() async throws {
        for count in [1, 4, 20] {
            for _ in 0..<5 {
                let start = CACurrentMediaTime()
                let model = PrintPreviewModel(assets: largePhotos(count))
                await model.load()
                let page = model.pages[0]
                await Task.detached {
                    let size = PaperFormat.tenByFifteen.size(for: page.imageSize)
                    _ = PrintPageDrawer.renderImage(page: page, pageSize: size,
                                                    scale: PrintPageDrawer.previewScale(for: size))
                }.value
                BenchmarkReport.record("first-page-of-\(count)", "ms", (CACurrentMediaTime() - start) * 1000)
            }
        }
    }

    func testRenderPreview() async throws {
        let model = PrintPreviewModel(assets: largePhotos(1))
        await model.load()
        let page = model.pages[0]
        let size = PaperFormat.a4Paper.size(for: page.imageSize)
        for style in DateRenderStyle.allCases {
            for _ in 0..<5 {
                let start = threadCPUMS()
                _ = PrintPageDrawer.renderImage(page: page, pageSize: size, settings: DateStampSettings(style: style),
                                                scale: PrintPageDrawer.previewScale(for: size))
                BenchmarkReport.record("render-preview", "\(style.rawValue)_cpu_ms", threadCPUMS() - start)
            }
        }
    }

    func testSharedPhotos() async throws {
        let folder = try XCTUnwrap(BenchmarkSettings.value("PHOTOS").map { URL(fileURLWithPath: $0) })
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted().suffix(20)
        for _ in 0..<3 {
            let providers = names.compactMap { NSItemProvider(contentsOf: folder.appendingPathComponent($0)) }
            let staging = SharedPhotoLoader.makeStagingDirectory()
            defer { SharedPhotoLoader.removeStagingDirectory(staging) }
            let before = footprintMB()
            let start = CACurrentMediaTime()
            let pages = await SharedPhotoLoader.pages(from: providers, stagingDirectory: staging)
            BenchmarkReport.record("share-20", "load_ms", (CACurrentMediaTime() - start) * 1000)
            BenchmarkReport.record("share-20", "retained_mb", footprintMB() - before)
            XCTAssertEqual(pages.count, 20)
        }
    }

    /// Writes a digest of rendered pixels: equal files before and after a change mean an identical output.
    func testRenderedPixelDigests() async throws {
        let small = libraryPhotos()
        let everySize = (0..<small.count).reduce(into: [String: PHAsset]()) { found, index in
            let photo = small.object(at: index)
            let key = "\(photo.pixelWidth)x\(photo.pixelHeight)"
            if found[key] == nil { found[key] = photo }
        }
        let photos = everySize.sorted { $0.key < $1.key }.map(\.value)
        let model = PrintPreviewModel(assets: photos)
        await model.load()
        for (index, page) in model.pages.enumerated() {
            for format in PaperFormat.allCases {
                let size = format.size(for: page.imageSize)
                for style in DateRenderStyle.allCases {
                    let settings = DateStampSettings(style: style)
                    for scale in [PrintPageDrawer.previewScale(for: size), PrintPageDrawer.printScale] {
                        let image = PrintPageDrawer.renderImage(page: page, pageSize: size, settings: settings,
                                                                scale: scale)
                        let data = try XCTUnwrap(image.cgImage?.dataProvider?.data as Data?)
                        let digest = SHA256.hash(data: data).prefix(8).map { String(format: "%02x", $0) }.joined()
                        BenchmarkReport.write(
                            "digest\t\(index)-\(format.rawValue)-\(style.rawValue)-\(Int(scale * 100))\t\(digest)"
                        )
                    }
                }
            }
        }
    }
}
