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

    func testReselectingMovesThePhotoToTheEndOfThePickOrder() {
        var selection = PhotoSelection()
        selection.beginSelecting()
        for id in ["a", "b", "c"] { selection.toggle(id) }
        selection.toggle("a")
        selection.toggle("a")
        XCTAssertEqual(selection.ids, ["b", "c", "a"])
        XCTAssertTrue(selection.isSelected("a"))
        XCTAssertEqual(selection.count, 3)
    }

    func testCancelForgetsWhatWasSelected() {
        var selection = PhotoSelection()
        selection.beginSelecting()
        selection.toggle("a")
        selection.cancel()
        XCTAssertFalse(selection.isSelected("a"))
        selection.beginSelecting()
        selection.toggle("a")
        XCTAssertEqual(selection.ids, ["a"])
    }

    func testEqualityFollowsModeAndPickOrder() {
        var first = PhotoSelection()
        var second = PhotoSelection()
        XCTAssertEqual(first, second)
        first.beginSelecting()
        XCTAssertNotEqual(first, second)
        second.beginSelecting()
        first.toggle("a")
        first.toggle("b")
        second.toggle("b")
        second.toggle("a")
        XCTAssertNotEqual(first, second)
    }
}
