import XCTest
@testable import PrintFamilyPhoto

final class PhotoSelectionTests: XCTestCase {
    func testStartsOutsideSelectMode() {
        let selection = PhotoSelection()
        XCTAssertFalse(selection.isSelecting)
        XCTAssertFalse(selection.canPrint)
        XCTAssertEqual(selection.title, "Photos")
    }

    func testToggleAndTitleCount() {
        var selection = PhotoSelection()
        selection.beginSelecting()
        XCTAssertEqual(selection.title, "Select Items")
        selection.toggle("a")
        XCTAssertEqual(selection.title, "1 Photo Selected")
        selection.toggle("b")
        XCTAssertEqual(selection.title, "2 Photos Selected")
        XCTAssertTrue(selection.canPrint)
        selection.toggle("a")
        XCTAssertFalse(selection.isSelected("a"))
        XCTAssertEqual(selection.ids, ["b"])
    }

    func testCancelClearsSelection() {
        var selection = PhotoSelection()
        selection.beginSelecting()
        selection.toggle("a")
        selection.cancel()
        XCTAssertFalse(selection.isSelecting)
        XCTAssertEqual(selection.count, 0)
        XCTAssertFalse(selection.canPrint)
    }
}
