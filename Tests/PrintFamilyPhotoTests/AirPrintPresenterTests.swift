import UIKit
import XCTest
@testable import PrintFamilyPhoto

@MainActor
final class AirPrintPresenterTests: XCTestCase {
    func testParentViewControllerIsReturnedToThePrintController() {
        let presenter = AirPrintPresenter()
        let parent = UIViewController()
        presenter.parentViewController = parent
        let returned = presenter.printInteractionControllerParentViewController(UIPrintInteractionController.shared)
        XCTAssertTrue(returned === parent)
    }

    func testNoParentViewControllerByDefault() {
        let presenter = AirPrintPresenter()
        XCTAssertNil(presenter.printInteractionControllerParentViewController(UIPrintInteractionController.shared))
    }

    func testPresentingNoPagesDoesNothing() {
        let presenter = AirPrintPresenter()
        let parent = UIViewController()
        var completed = false
        presenter.present(pages: [], format: .tenByFifteen, from: parent) { _, _ in completed = true }
        XCTAssertFalse(completed)
        XCTAssertNil(presenter.parentViewController)
    }

    func testParentViewControllerIsExposedAndHeldWeakly() {
        let presenter = AirPrintPresenter()
        autoreleasepool {
            let controller = UIViewController()
            presenter.parentViewController = controller
            let returned = presenter.printInteractionControllerParentViewController(.shared)
            XCTAssertTrue(returned === controller)
        }
        XCTAssertNil(presenter.printInteractionControllerParentViewController(.shared))
    }
}
