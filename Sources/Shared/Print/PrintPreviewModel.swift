import Foundation

@MainActor
final class PrintPreviewModel: ObservableObject {
    @Published private(set) var pages: [PrintPage] = []
    @Published private(set) var isLoading = true
    @Published var format: PaperFormat = .tenByFifteen

    private let loader: () async -> [PrintPage]

    /// `loader` produces the pages (from the photo library in the app, from shared files in the extension).
    init(loader: @escaping () async -> [PrintPage]) {
        self.loader = loader
    }

    func load() async {
        pages = await loader()
        isLoading = false
    }
}
