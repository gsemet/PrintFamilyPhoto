import Photos
import SwiftUI

/// A photo fitted to the screen, with a Print button in the toolbar and retry on load failure.
struct FullScreenPhotoView: View {
    private enum LoadState {
        case loading
        case loaded(UIImage)
        case failed
    }

    let item: PhotoItem
    let onPrint: () -> Void

    @State private var loadState: LoadState = .loading
    @State private var reloadToken = UUID()

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            switch loadState {
            case .loading:
                ProgressView()
            case .loaded(let image):
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            case .failed:
                ContentUnavailableView {
                    Label("Unable to Load Photo", systemImage: "exclamationmark.triangle")
                } actions: {
                    Button("Try Again") {
                        loadState = .loading
                        reloadToken = UUID()
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: onPrint) { Image(systemName: "printer") }
                    .accessibilityLabel("Print")
            }
        }
        .task(id: reloadToken) {
            if let loaded = await PhotoImageLoader.image(for: item.asset, maxSide: 2048) {
                loadState = .loaded(loaded)
            } else if !Task.isCancelled {
                loadState = .failed
            }
        }
    }
}
