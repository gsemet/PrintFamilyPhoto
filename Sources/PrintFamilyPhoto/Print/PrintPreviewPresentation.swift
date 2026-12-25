import SwiftUI
import UIKit

extension View {
    /// Shows the print preview: over the whole window on iPad, where a sheet leaves the photo small,
    /// and as a sheet on iPhone.
    @ViewBuilder
    func printPreview<Item: Identifiable, Preview: View>(
        item: Binding<Item?>,
        @ViewBuilder preview: @escaping (Item) -> Preview
    ) -> some View {
        if UIDevice.current.userInterfaceIdiom == .pad {
            fullScreenCover(item: item, content: preview)
        } else {
            sheet(item: item, content: preview)
        }
    }
}
