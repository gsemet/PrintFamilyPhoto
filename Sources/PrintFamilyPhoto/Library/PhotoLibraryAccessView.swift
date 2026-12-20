import SwiftUI

/// Shows the access flow, then the grid.
struct PhotoLibraryAccessView: View {
    @StateObject private var model = PhotoAccessModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch model.screen {
            case .request:
                ProgressView("Waiting for photo access")
            case .explanation:
                AccessExplanationView()
            case .grid:
                LibraryTabView(isLimitedAccess: false)
                    .id(model.status)
            case .limitedGrid:
                LibraryTabView(isLimitedAccess: true)
                    .id(model.status)
            }
        }
        .task { await model.requestIfNeeded() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refresh() }
        }
    }
}

struct AccessExplanationView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("Photo access is off")
                .font(.title2.bold())
            Text("Print Family Photo needs to see your photos so you can choose which ones to print. "
                + "Allow access to your photos in Settings.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
    }
}
