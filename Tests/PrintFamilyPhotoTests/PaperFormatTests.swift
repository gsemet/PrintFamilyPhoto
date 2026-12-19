import XCTest
@testable import PrintFamilyPhoto

final class PaperFormatTests: XCTestCase {
    func testExactlyThreeFormats() {
        XCTAssertEqual(PaperFormat.allCases, [.tenByFifteen, .thirteenByEighteen, .a4Paper])
    }

    func testNames() {
        XCTAssertEqual(PaperFormat.tenByFifteen.name, "10x15 cm (4x6 in)")
        XCTAssertEqual(PaperFormat.thirteenByEighteen.name, "13x18 cm")
        XCTAssertEqual(PaperFormat.a4Paper.name, "A4")
    }

    func testSizesInPoints() {
        XCTAssertEqual(PaperFormat.tenByFifteen.size, CGSize(width: 288, height: 432))
        XCTAssertEqual(PaperFormat.thirteenByEighteen.size.width, 13 * 72 / 2.54, accuracy: 0.001)
        XCTAssertEqual(PaperFormat.thirteenByEighteen.size.height, 18 * 72 / 2.54, accuracy: 0.001)
        XCTAssertEqual(PaperFormat.a4Paper.size.width, 595.28, accuracy: 0.01)
        XCTAssertEqual(PaperFormat.a4Paper.size.height, 841.89, accuracy: 0.01)
    }
}
