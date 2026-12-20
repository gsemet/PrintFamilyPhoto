import XCTest
@testable import PrintFamilyPhoto

@MainActor
private final class FakeAuthorizer: PhotoAuthorizing {
    var status: PhotoAccessStatus
    let granted: PhotoAccessStatus
    private(set) var requests = 0

    init(status: PhotoAccessStatus, granted: PhotoAccessStatus = .authorized) {
        self.status = status
        self.granted = granted
    }

    func currentStatus() -> PhotoAccessStatus { status }

    func requestAccess() async -> PhotoAccessStatus {
        requests += 1
        status = granted
        return granted
    }
}

@MainActor
final class PhotoLibraryAccessTests: XCTestCase {
    func testStatusToScreen() {
        XCTAssertEqual(PhotoAccessStatus.notDetermined.screen, .request)
        XCTAssertEqual(PhotoAccessStatus.denied.screen, .denied)
        XCTAssertEqual(PhotoAccessStatus.restricted.screen, .restricted)
        XCTAssertEqual(PhotoAccessStatus.limited.screen, .limitedGrid)
        XCTAssertEqual(PhotoAccessStatus.authorized.screen, .grid)
    }

    func testNotDeterminedRequestsAccess() async {
        let fake = FakeAuthorizer(status: .notDetermined)
        let model = PhotoAccessModel(authorizer: fake)
        await model.requestIfNeeded()
        XCTAssertEqual(fake.requests, 1)
        XCTAssertEqual(model.screen, .grid)
    }

    func testDeniedAfterRequestShowsDeniedScreen() async {
        let fake = FakeAuthorizer(status: .notDetermined, granted: .denied)
        let model = PhotoAccessModel(authorizer: fake)
        await model.requestIfNeeded()
        XCTAssertEqual(model.screen, .denied)
    }

    func testRestrictedShowsRestrictedScreen() async {
        let fake = FakeAuthorizer(status: .restricted)
        let model = PhotoAccessModel(authorizer: fake)
        await model.requestIfNeeded()
        XCTAssertEqual(fake.requests, 0)
        XCTAssertEqual(model.screen, .restricted)
    }

    func testDecidedStatusIsNotRequestedAgain() async {
        let fake = FakeAuthorizer(status: .denied)
        let model = PhotoAccessModel(authorizer: fake)
        await model.requestIfNeeded()
        XCTAssertEqual(fake.requests, 0)
        XCTAssertEqual(model.screen, .denied)
    }

    func testRefreshAfterSettingsShowsGrid() {
        let fake = FakeAuthorizer(status: .denied)
        let model = PhotoAccessModel(authorizer: fake)
        fake.status = .authorized
        model.refresh()
        XCTAssertEqual(model.screen, .grid)
    }
}
