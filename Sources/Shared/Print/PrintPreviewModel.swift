import Foundation

@MainActor
final class PrintPreviewModel: ObservableObject {
    @Published private(set) var pages: [PrintPage] = []
    @Published private(set) var isLoading = true
    /// The page being looked at. An identifier, not an index, so that it stays when another page is removed.
    @Published var currentPageID: String?
    /// True once the unreadable photos have been removed from `pages`.
    @Published private(set) var isChecked = false
    /// True from the tap on Print until the print sheet opens.
    @Published private(set) var isPrintPending = false
    @Published var format: PaperFormat {
        didSet { if format != oldValue { format.saveAsDefault(to: defaults) } }
    }
    @Published var dateSettings: DateStampSettings {
        didSet { dateSettings.save(to: defaults, changedFrom: oldValue) }
    }

    private let loader: @MainActor () async -> [PrintPage]
    private let isReadable: @Sendable (PrintPage) -> Bool
    private let defaults: UserDefaults

    /// `loader` produces the pages (from the photo library in the app, from shared files in the extension).
    init(
        defaults: UserDefaults = SharedSettings.store,
        isReadable: @escaping @Sendable (PrintPage) -> Bool = { $0.isReadable() },
        loader: @escaping @MainActor () async -> [PrintPage]
    ) {
        self.defaults = defaults
        self.isReadable = isReadable
        self.format = PaperFormat.loadDefault(from: defaults)
        self.dateSettings = DateStampSettings.load(from: defaults)
        self.loader = loader
    }

    /// Takes up the settings changed meanwhile by the other process (the app or the share extension).
    func reloadSettings() {
        let storedFormat = PaperFormat.loadDefault(from: defaults)
        if format != storedFormat { format = storedFormat }
        let storedSettings = DateStampSettings.load(from: defaults)
        if dateSettings != storedSettings { dateSettings = storedSettings }
    }

    func load() async {
        isChecked = false
        pages = await loader()
        currentPageID = pages.first?.id
        isLoading = false
    }

    var currentIndex: Int { pages.firstIndex { $0.id == currentPageID } ?? 0 }

    /// Printing waits for the check, so that a damaged photo never comes out as a page without its photo.
    var isReadyToPrint: Bool { isPrintPending && isChecked }

    func requestPrint() {
        isPrintPending = !pages.isEmpty
    }

    /// Ends a print request, because the print sheet opens or because the preview closes.
    func endPrintRequest() {
        isPrintPending = false
    }

    /// Checks every photo in the background, one at a time, then removes those that have nothing to print.
    /// They go together at the end, so that the preview changes at most once.
    func removeUnreadablePages() async {
        var unreadable: Set<String> = []
        for page in pages {
            let canPrint = await Task.detached(priority: .utility) { [isReadable] in isReadable(page) }.value
            guard !Task.isCancelled else { return }
            if !canPrint { unreadable.insert(page.id) }
        }
        remove(unreadable)
        isChecked = true
    }

    /// Keeps the displayed page, or shows the next one left (else the previous one) when it is removed.
    private func remove(_ ids: Set<String>) {
        guard !ids.isEmpty else { return }
        let index = currentIndex
        let isKept = { (page: PrintPage) in !ids.contains(page.id) }
        currentPageID = (pages[index...].first(where: isKept) ?? pages[..<index].last(where: isKept))?.id
        pages.removeAll { ids.contains($0.id) }
        if pages.isEmpty { isPrintPending = false }
    }

    /// Decodes the pages next to the displayed one in the background, so that swiping shows them at once.
    func prepareNeighbours(of index: Int) async {
        for neighbour in [index + 1, index - 1] where pages.indices.contains(neighbour) {
            guard !Task.isCancelled else { return }
            let page = pages[neighbour]
            await Task.detached(priority: .utility) { page.prepareImage() }.value
        }
    }
}
