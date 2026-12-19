import Photos
import SwiftUI

/// A photo fitted to the screen, with a Print button in the toolbar.
struct FullScreenPhotoView: View {
    let item: PhotoItem
    let onPrint: () -> Void

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                ProgressView()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: onPrint) { Image(systemName: "printer") }
                    .accessibilityLabel("Print")
            }
        }
        .task { image = await PhotoImageLoader.image(for: item.asset, maxSide: 2048) }
    }
}
