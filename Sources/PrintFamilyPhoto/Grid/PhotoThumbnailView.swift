import Photos
import SwiftUI

/// A square thumbnail cropped to fill. `isSelected` is nil outside Select mode.
struct PhotoThumbnailView: View {
    let asset: PHAsset
    let isSelected: Bool?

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
            .overlay(alignment: .bottomTrailing) {
                if let isSelected {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.8), Color.accentColor)
                        .shadow(radius: 1)
                        .padding(4)
                }
            }
            .opacity(isSelected == true ? 0.8 : 1)
            .onAppear(perform: start)
            .onDisappear(perform: stop)
    }

    private func start() {
        guard image == nil else { return }
        let side = 200 * UIScreen.main.scale
        request = ThumbnailLoader.shared.load(asset, side: side) { image = $0 }
    }

    private func stop() {
        if let request { ThumbnailLoader.shared.cancel(request) }
        request = nil
    }
}
