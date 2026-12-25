import SwiftUI
import UIKit

/// The "Print Family Photo" share extension: opens the print preview on the photos shared from Photos.
final class ShareViewController: UIViewController {
    private var didFinishRequest = false
    private let stagingDirectory = SharedPhotoLoader.makeStagingDirectory()

    deinit {
        SharedPhotoLoader.removeStagingDirectory(stagingDirectory)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        if UIDevice.current.userInterfaceIdiom == .pad {
            // The system shows the extension in a small form sheet by default, and limits this to the screen.
            preferredContentSize = CGSize(width: 2000, height: 2000)
        }
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        let staging = stagingDirectory
        let root = PrintPreviewView(
            model: PrintPreviewModel {
                await SharedPhotoLoader.pages(from: providers, stagingDirectory: staging)
            },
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
        // Complete/cancel the extension and free staged files if dismissed via swipe-down.
        if isBeingDismissed && !didFinishRequest {
            didFinishRequest = true
            SharedPhotoLoader.removeStagingDirectory(stagingDirectory)
            let cancelled = NSError(domain: NSCocoaErrorDomain, code: NSUserCancelledError)
            extensionContext?.cancelRequest(withError: cancelled)
        }
    }

    private func completeExtension() {
        guard !didFinishRequest else { return }
        didFinishRequest = true
        SharedPhotoLoader.removeStagingDirectory(stagingDirectory)
        extensionContext?.completeRequest(returningItems: nil)
    }
}
