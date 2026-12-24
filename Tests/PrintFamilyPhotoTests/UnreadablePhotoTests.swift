import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import XCTest
@testable import PrintFamilyPhoto

/// Damaged photos have a readable header, so they enter the batch: the preview removes them afterwards.
@MainActor
final class UnreadablePhotoTests: XCTestCase {
    private func photo(_ color: UIColor, _ type: UTType = .jpeg, size: CGSize = CGSize(width: 600, height: 400),
                       detailed: Bool = false) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            color.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            guard detailed else { return }
            for column in 0..<Int(size.width) {
                UIColor(hue: CGFloat(column * 37 % 101) / 101, saturation: 1, brightness: 1, alpha: 1).setFill()
                context.fill(CGRect(x: column, y: column * 7 % 40, width: 1, height: Int(size.height) - 40))
            }
        }
        let data = NSMutableData()
        let identifier = type.identifier as CFString
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, identifier, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(image.cgImage), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    /// Keeps the header and drops the pixels, as in a file whose copy was interrupted.
    private func damaged(_ type: UTType = .jpeg, size: CGSize = CGSize(width: 600, height: 400)) throws -> Data {
        let data = try photo(.red, type, size: size, detailed: true)
        let marker = [UTType.jpeg: Data([0xFF, 0xDA]), .png: Data("IDAT".utf8), .heic: Data("mdat".utf8)][type]
        let pixels = try XCTUnwrap(data.range(of: try XCTUnwrap(marker))).upperBound + 12
        return data[..<pixels]
    }

    private func page(_ id: String, _ color: UIColor = .red) throws -> PrintPage {
        try XCTUnwrap(PrintPage.make(id: id, original: photo(color), creation: nil))
    }

    private func damagedPage(_ id: String) throws -> PrintPage {
        try XCTUnwrap(PrintPage.make(id: id, original: damaged(), creation: nil))
    }

    private func model(_ pages: [PrintPage]) throws -> PrintPreviewModel {
        PrintPreviewModel(defaults: try XCTUnwrap(UserDefaults(suiteName: "UnreadablePhotoTests"))) { pages }
    }

    func testDamagedPhotoIsFoundInEveryLazilyDecodedFormat() throws {
        for type in [UTType.jpeg, .png, .heic] {
            // The square one is decoded at once, for its size: that does not tell that it is damaged.
            for size in [CGSize(width: 600, height: 400), CGSize(width: 500, height: 500)] {
                let sound = try photo(.red, type, size: size, detailed: true)
                XCTAssertTrue(try XCTUnwrap(PrintPage.make(id: "a", original: sound, creation: nil)).isReadable())
                let bad = try damaged(type, size: size)
                let page = try XCTUnwrap(PrintPage.make(id: "b", original: bad, creation: nil), "\(type)")
                XCTAssertFalse(page.isReadable(), "\(type) \(size)")
            }
        }
        XCTAssertTrue(PrintPage(id: "c", image: UIImage()).isReadable())
    }

    /// Part of a family photo is worth printing: only a page without any photo is removed.
    func testPhotoCutShortIsKept() throws {
        for type in [UTType.jpeg, .png] {
            let data = try photo(.red, type, size: CGSize(width: 3000, height: 2000), detailed: true)
            let page = try XCTUnwrap(PrintPage.make(id: "a", original: data.prefix(data.count / 2), creation: nil))
            XCTAssertTrue(page.isReadable(), "\(type)")
        }
    }

    func testPlainDarkAndLightPhotosAreKept() throws {
        for type in [UTType.jpeg, .png, .heic] {
            for color in [UIColor.black, .white] {
                let page = try XCTUnwrap(PrintPage.make(id: "a", original: photo(color, type), creation: nil))
                XCTAssertTrue(page.isReadable(), "\(type) \(color)")
            }
        }
    }

    func testDamagedPhotosLeaveTheBatchAndTheOthersKeepTheirOrder() async throws {
        let model = try model([damagedPage("a"), page("b"), damagedPage("c"), page("d"), damagedPage("e")])
        await model.load()
        XCTAssertEqual(model.pages.count, 5)
        XCTAssertFalse(model.isChecked)
        await model.removeUnreadablePages()
        XCTAssertEqual(model.pages.map(\.id), ["b", "d"])
        XCTAssertTrue(model.isChecked)
    }

    func testDisplayedPageStaysOrGivesWayToItsNeighbour() async throws {
        for (shown, expected) in [("b", "b"), ("d", "d"), ("a", "b"), ("c", "d"), ("e", "d")] {
            let model = try model([damagedPage("a"), page("b"), damagedPage("c"), page("d"), damagedPage("e")])
            await model.load()
            XCTAssertEqual(model.currentPageID, "a")
            model.currentPageID = shown
            await model.removeUnreadablePages()
            XCTAssertEqual(model.currentPageID, expected, "showing \(shown)")
            XCTAssertEqual(model.pages[model.currentIndex].id, expected)
        }
    }

    func testPrintWaitsForTheCheck() async throws {
        let model = try model([page("a"), damagedPage("b")])
        model.requestPrint()
        XCTAssertFalse(model.isPrintPending, "Nothing to print yet")
        await model.load()
        model.requestPrint()
        XCTAssertTrue(model.isPrintPending)
        XCTAssertFalse(model.isReadyToPrint)
        await model.removeUnreadablePages()
        XCTAssertTrue(model.isReadyToPrint)
        XCTAssertEqual(model.pages.map(\.id), ["a"])
        model.endPrintRequest()
        XCTAssertFalse(model.isReadyToPrint)
        model.requestPrint()
        XCTAssertTrue(model.isReadyToPrint, "No wait once the photos are checked")
    }

    func testNothingIsPrintedWhenEveryPhotoIsDamaged() async throws {
        let model = try model([damagedPage("a"), damagedPage("b")])
        await model.load()
        model.requestPrint()
        await model.removeUnreadablePages()
        XCTAssertTrue(model.pages.isEmpty)
        XCTAssertNil(model.currentPageID)
        XCTAssertFalse(model.isReadyToPrint)
    }

    func testClosingThePreviewStopsTheCheck() async throws {
        let model = try model([page("a"), damagedPage("b")])
        await model.load()
        model.requestPrint()
        let check = Task { await model.removeUnreadablePages() }
        check.cancel()
        await check.value
        XCTAssertEqual(model.pages.count, 2)
        XCTAssertFalse(model.isReadyToPrint)
    }

    /// The real preview keeps showing the same photo when pages before and after it are removed, and shows the
    /// next one when the displayed page is removed.
    func testPreviewOnScreenFollowsTheDisplayedPhoto() async throws {
        for (shown, before, after) in [("d", UIColor.green, UIColor.green), ("c", nil, .green), ("b", .red, .red)] {
            let pages = try [damagedPage("a"), page("b", .red), damagedPage("c"), page("d", .green),
                             damagedPage("e"), page("f", .blue)]
            let gate = DispatchSemaphore(value: 0)
            let model = PrintPreviewModel(
                defaults: try XCTUnwrap(UserDefaults(suiteName: "UnreadablePhotoTests")),
                isReadable: { page in
                    if page.id == "a" { gate.wait() }
                    return page.isReadable()
                },
                loader: { pages }
            )
            let window = try show(PrintPreviewView(model: model))
            defer { window.rootViewController = nil }
            try await waitUntil("loaded") { !model.isLoading }
            model.currentPageID = shown
            if let before { try await waitUntil("\(shown) shown") { self.centre(of: window, is: before) } }
            // Let the pager come to rest, as it is when someone looks at a page.
            try await Task.sleep(for: .milliseconds(600))

            gate.signal()
            try await waitUntil("checked") { model.isChecked }
            XCTAssertEqual(model.pages.map(\.id), ["b", "d", "f"])
            if before == nil { try await waitUntil("next shown") { self.centre(of: window, is: after) } }
            for _ in 0..<20 {
                try await Task.sleep(for: .milliseconds(40))
                XCTAssertTrue(centre(of: window, is: after), "\(shown) moved")
            }
            XCTAssertEqual(model.currentPageID, shown == "c" ? "d" : shown)
        }
    }

    private func show(_ view: PrintPreviewView) throws -> UIWindow {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: view)
        window.windowLevel = .alert
        window.makeKeyAndVisible()
        return window
    }

    private func waitUntil(_ what: String, _ condition: () -> Bool) async throws {
        for _ in 0..<1000 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Timed out: \(what)")
    }

    /// Whether the middle of the window, inside the displayed photo, is mostly of this primary colour.
    private func centre(of window: UIWindow, is color: UIColor) -> Bool {
        var pixel = [UInt8](repeating: 0, count: 4)
        let space = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                      space: space, bitmapInfo: info) else { return false }
        context.translateBy(x: -window.bounds.midX, y: -window.bounds.midY)
        UIGraphicsPushContext(context)
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        UIGraphicsPopContext()
        guard let wanted = color.cgColor.components, wanted.count == 4 else { return false }
        return (0..<3).allSatisfy { wanted[$0] > 0.5 ? pixel[$0] > 180 : pixel[$0] < 110 }
    }
}
