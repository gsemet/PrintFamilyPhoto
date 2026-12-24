import SwiftUI

@main
struct PrintFamilyPhotoApp: App {
    init() {
        Task.detached(priority: .utility) { StagedPhoto.removeLeftovers() }
    }

    var body: some Scene {
        WindowGroup {
            PhotoLibraryAccessView()
        }
    }
}
