import UIKit

/// Draws one page per photo with `PrintLayout`, the same layout as the preview.
final class PrintPageRenderer: UIPrintPageRenderer {
    private let pages: [PrintPage]
    private let settings: DateStampSettings

    init(pages: [PrintPage], settings: DateStampSettings = DateStampSettings()) {
        self.pages = pages
        self.settings = settings
        super.init()
    }

    override var numberOfPages: Int { pages.count }

    override func drawPage(at pageIndex: Int, in printableRect: CGRect) {
        guard pages.indices.contains(pageIndex),
              let context = UIGraphicsGetCurrentContext() else { return }
        prepareImages(after: pageIndex)
        autoreleasepool {
            PrintPageDrawer.draw(page: pages[pageIndex], in: paperRect, settings: settings, context: context)
        }
    }

    /// Decodes the next two pages in the background while this one is drawn.
    private func prepareImages(after pageIndex: Int) {
        for page in pages.dropFirst(pageIndex + 1).prefix(2) {
            DispatchQueue.global(qos: .userInitiated).async { page.prepareImage() }
        }
    }
}

/// A completion callback that can be called once and is released as soon as it is taken.
@MainActor
private final class PendingCompletion {
    private var callback: (@MainActor (Bool, Error?) -> Void)?

    init(_ callback: (@MainActor (Bool, Error?) -> Void)?) {
        self.callback = callback
    }

    func take() -> (@MainActor (Bool, Error?) -> Void)? {
        defer { callback = nil }
        return callback
    }
}

/// Opens the iOS print sheet (AirPrint) for the pages on the chosen paper format.
@MainActor
final class AirPrintPresenter: NSObject, ObservableObject, UIPrintInteractionControllerDelegate {
    private var format: PaperFormat = .tenByFifteen
    weak var parentViewController: UIViewController?

    func present(
        pages: [PrintPage],
        format: PaperFormat,
        settings: DateStampSettings = DateStampSettings(),
        from parent: UIViewController? = nil,
        onCompletion: (@MainActor (Bool, Error?) -> Void)? = nil
    ) {
        guard !pages.isEmpty else { return }
        self.format = format
        if let parent { self.parentViewController = parent }
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .photo
        info.jobName = AppInfo.name
        let controller = UIPrintInteractionController.shared
        controller.printInfo = info
        controller.showsPaperSelectionForLoadedPapers = true
        controller.printPageRenderer = PrintPageRenderer(pages: pages, settings: settings)
        controller.delegate = self

        let finish = Self.completionHandler(onCompletion)

        if let hostView = parentViewController?.view {
            let anchor: CGRect
            if UIDevice.current.userInterfaceIdiom == .pad {
                anchor = CGRect(
                    x: hostView.bounds.midX,
                    y: max(hostView.bounds.minY, hostView.bounds.maxY - 64),
                    width: 1,
                    height: 1
                )
            } else {
                anchor = hostView.bounds
            }
            controller.present(from: anchor, in: hostView, animated: true, completionHandler: finish)
        } else {
            controller.present(animated: true, completionHandler: finish)
        }
    }

    /// The handler given to the print controller: it detaches the renderer and the delegate from the
    /// shared controller, then calls `onCompletion` once and lets go of it. The shared controller keeps
    /// its last handler after calling it, so a handler that kept `onCompletion` would keep the caller's
    /// pages, and their decoded photos, in memory until the next print.
    static func completionHandler(
        _ onCompletion: (@MainActor (Bool, Error?) -> Void)?
    ) -> UIPrintInteractionController.CompletionHandler {
        let pending = PendingCompletion(onCompletion)
        return { printController, completed, error in
            printController.printPageRenderer = nil
            printController.delegate = nil
            pending.take()?(completed, error)
        }
    }

    func printInteractionControllerParentViewController(
        _ printInteractionController: UIPrintInteractionController
    ) -> UIViewController? {
        parentViewController
    }

    func printInteractionController(
        _ printInteractionController: UIPrintInteractionController,
        choosePaper paperList: [UIPrintPaper]
    ) -> UIPrintPaper {
        UIPrintPaper.bestPaper(forPageSize: format.size, withPapersFrom: paperList)
    }
}
