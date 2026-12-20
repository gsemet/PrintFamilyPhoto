import SwiftUI

/// Root tab container: Photos (default) and Collections.
struct LibraryTabView: View {
    var body: some View {
        TabView {
            PhotoGridView()
                .tabItem {
                    Label("Photos", systemImage: "photo.on.rectangle")
                }
            PhotoCollectionsView()
                .tabItem {
                    Label("Collections", systemImage: "rectangle.stack")
                }
        }
    }
}
