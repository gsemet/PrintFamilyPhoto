import UIKit

/// Draws one page per photo with `PrintLayout`, the same layout as the preview.
final class PrintPageRenderer: UIPrintPageRenderer {
    private let pages: [PrintPage]

    init(pages: [PrintPage]) {
        self.pages = pages
        super.init()
    }

    override var numberOfPages: Int { pages.count }

    override func drawPage(at pageIndex: Int, in printableRect: CGRect) {
        guard pages.indices.contains(pageIndex) else { return }
        let page = pages[pageIndex]
        let layout = PrintLayout(pageSize: paperRect.size, photoSize: page.image.size)
        page.image.draw(in: layout.photoRect.offsetBy(dx: paperRect.minX, dy: paperRect.minY))
        guard let text = page.dateText else { return }
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: layout.dateFontSize),
            .foregroundColor: UIColor.black,
            .paragraphStyle: style
        ]
        text.draw(in: layout.dateRect.offsetBy(dx: paperRect.minX, dy: paperRect.minY), withAttributes: attributes)
    }
}

/// Opens the iOS print sheet (AirPrint) for the pages on the chosen paper format.
final class AirPrintPresenter: NSObject, UIPrintInteractionControllerDelegate {
    private var format: PaperFormat = .tenByFifteen

    func present(pages: [PrintPage], format: PaperFormat) {
        guard !pages.isEmpty else { return }
        self.format = format
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .photo
        info.jobName = AppInfo.name
        let controller = UIPrintInteractionController.shared
        controller.printInfo = info
        controller.printPageRenderer = PrintPageRenderer(pages: pages)
        controller.delegate = self
        controller.present(animated: true, completionHandler: nil)
    }

    func printInteractionController(_ printInteractionController: UIPrintInteractionController,
                                    choosePaper paperList: [UIPrintPaper]) -> UIPrintPaper {
        UIPrintPaper.bestPaper(forPageSize: format.size, withPapersFrom: paperList)
    }
}
