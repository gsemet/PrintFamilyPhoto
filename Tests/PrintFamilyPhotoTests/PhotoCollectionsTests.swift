import XCTest
@testable import PrintFamilyPhoto

private struct TestCollectionEntry: Equatable, Identifiable {
    let id: String
    let title: String
    let count: Int
}

final class PhotoCollectionsTests: XCTestCase {
    func testDropsEmptyCollectionsAndEmptySections() {
        let smart = [
            TestCollectionEntry(id: "s1", title: "Recents", count: 12),
            TestCollectionEntry(id: "s2", title: "Favorites", count: 0)
        ]
        let shared = [
            TestCollectionEntry(id: "sh1", title: "Empty Shared", count: 0)
        ]
        let user = [
            TestCollectionEntry(id: "u1", title: "Summer", count: 5)
        ]

        let sections = PhotoCollectionCatalog.buildSections(
            smart: smart,
            shared: shared,
            user: user
        ) { $0.count }

        XCTAssertEqual(sections.map(\.kind), [.smartAlbums, .userAlbums])
        XCTAssertEqual(sections[0].items.map(\.id), ["s1"])
        XCTAssertEqual(sections[1].items.map(\.id), ["u1"])
    }

    func testEmptyCatalogProducesNoSections() {
        let sections = PhotoCollectionCatalog.buildSections(
            smart: [TestCollectionEntry](),
            shared: [],
            user: []
        ) { $0.count }
        XCTAssertTrue(sections.isEmpty)
    }
}
