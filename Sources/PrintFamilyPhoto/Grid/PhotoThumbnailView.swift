import Photos
import SwiftUI

/// Square cover thumbnail used by Collections cards; adapts to the environment's display scale.
struct PhotoThumbnailView: View {
    let asset: PHAsset
    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?
    @State private var request: PHImageRequestID?

    var body: some View {
        Color(.secondarySystemBackground)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipped()
            .task(id: asset.localIdentifier) {
                stop()
                let side = 200 * max(1, displayScale)
                request = ThumbnailLoader.shared.load(asset, side: side) { image = $0 }
            }
            .onDisappear(perform: stop)
    }

    private func stop() {
        if let request { ThumbnailLoader.shared.cancel(request) }
        request = nil
    }
}
