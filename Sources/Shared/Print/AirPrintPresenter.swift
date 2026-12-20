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
        PrintPageDrawer.draw(page: pages[pageIndex], in: paperRect, settings: settings, context: context)
    }
}

/// Opens the iOS print sheet (AirPrint) for the pages on the chosen paper format.
final class AirPrintPresenter: NSObject, ObservableObject, UIPrintInteractionControllerDelegate {
    private var format: PaperFormat = .tenByFifteen
    weak var parentViewController: UIViewController?

    func present(
        pages: [PrintPage],
        format: PaperFormat,
        settings: DateStampSettings = DateStampSettings(),
        from parent: UIViewController? = nil,
        onCompletion: ((Bool, Error?) -> Void)? = nil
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
        if let hostView = parentViewController?.view {
            controller.present(from: hostView.bounds, in: hostView, animated: true) { _, completed, error in
                onCompletion?(completed, error)
            }
        } else {
            controller.present(animated: true) { _, completed, error in
                onCompletion?(completed, error)
            }
        }
    }

    func printInteractionControllerParentViewController(
        _ printInteractionController: UIPrintInteractionController
    ) -> UIViewController? {
        parentViewController
    }

    func printInteractionController(_ printInteractionController: UIPrintInteractionController,
                                    choosePaper paperList: [UIPrintPaper]) -> UIPrintPaper {
        UIPrintPaper.bestPaper(forPageSize: format.size, withPapersFrom: paperList)
    }
}
