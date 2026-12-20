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
}
