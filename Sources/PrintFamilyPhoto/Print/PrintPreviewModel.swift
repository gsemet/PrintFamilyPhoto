import Photos

@MainActor
final class PrintPreviewModel: ObservableObject {
    @Published private(set) var pages: [PrintPage] = []
    @Published private(set) var isLoading = true
    @Published var format: PaperFormat = .tenByFifteen

    private let assets: [PHAsset]

    init(assets: [PHAsset]) {
        self.assets = assets
    }

    func load() async {
        var loaded: [PrintPage] = []
        for asset in assets {
            if let page = await PrintPage.load(asset) { loaded.append(page) }
        }
        pages = loaded
        isLoading = false
    }
}
