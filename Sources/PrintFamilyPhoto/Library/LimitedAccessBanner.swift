import Photos
import PhotosUI
import SwiftUI

/// Compact bar shown when Limited Photo Library access is active, letting users add or change photos.
struct LimitedAccessBanner: View {
    var body: some View {
        HStack {
            Text("Limited photo access")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Manage") {
                if let top = ActiveWindowPresenter.topViewController() {
                    PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: top)
                }
            }
            .font(.footnote.weight(.semibold))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(.secondarySystemBackground))
    }
}
