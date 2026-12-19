import XCTest
@testable import PrintFamilyPhoto

final class AppInfoTests: XCTestCase {
    func testAppNameIsSet() {
        XCTAssertFalse(AppInfo.name.isEmpty)
    }
}
