import SwiftUI
import UIKit

/// The "Print Family Photo" share extension: opens the print preview on the photos shared from Photos.
final class ShareViewController: UIViewController {
    private var didFinishRequest = false

    override func viewDidLoad() {
        super.viewDidLoad()
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        let root = PrintPreviewView(
            model: PrintPreviewModel { await SharedPhotoLoader.pages(from: providers) },
            hostController: self,
            onDone: { [weak self] in self?.completeExtension() }
        )
        let host = UIHostingController(rootView: root)
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // Complete/cancel the extension if the user dismissed the sheet via swipe-down.
        if isBeingDismissed && !didFinishRequest {
            didFinishRequest = true
            let cancelled = NSError(domain: NSCocoaErrorDomain, code: NSUserCancelledError)
            extensionContext?.cancelRequest(withError: cancelled)
        }
    }

    private func completeExtension() {
        guard !didFinishRequest else { return }
        didFinishRequest = true
        extensionContext?.completeRequest(returningItems: nil)
    }
}
