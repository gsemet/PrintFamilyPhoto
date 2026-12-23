import Foundation

@MainActor
final class PrintPreviewModel: ObservableObject {
    @Published private(set) var pages: [PrintPage] = []
    @Published private(set) var isLoading = true
    @Published var format: PaperFormat {
        didSet { format.saveAsDefault(to: defaults) }
    }
    @Published var dateSettings: DateStampSettings {
        didSet { dateSettings.save(to: defaults) }
    }

    private let loader: @MainActor () async -> [PrintPage]
    private let defaults: UserDefaults

    /// `loader` produces the pages (from the photo library in the app, from shared files in the extension).
    init(defaults: UserDefaults = .standard, loader: @escaping @MainActor () async -> [PrintPage]) {
        self.defaults = defaults
        self.format = PaperFormat.loadDefault(from: defaults)
        self.dateSettings = DateStampSettings.load(from: defaults)
        self.loader = loader
    }

    func load() async {
        pages = await loader()
        isLoading = false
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
