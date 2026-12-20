import SwiftUI

/// Root tab container: Photos (default) and Collections.
struct LibraryTabView: View {
    let isLimitedAccess: Bool

    init(isLimitedAccess: Bool = false) {
        self.isLimitedAccess = isLimitedAccess
    }

    var body: some View {
        TabView {
            PhotoGridView(isLimitedAccess: isLimitedAccess)
                .tabItem {
                    Label("Photos", systemImage: "photo.on.rectangle")
                }
            PhotoCollectionsView(isLimitedAccess: isLimitedAccess)
                .tabItem {
                    Label("Collections", systemImage: "rectangle.stack")
                }
        }
    }
}
