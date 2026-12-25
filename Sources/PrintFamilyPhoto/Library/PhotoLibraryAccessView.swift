import PhotosUI
import SwiftUI

private struct PickedPrintBatch: Identifiable {
    let id = UUID()
    let items: [PhotosPickerItem]
}

/// Shows the access flow, then the grid.
struct PhotoLibraryAccessView: View {
    @StateObject private var model = PhotoAccessModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch model.screen {
            case .request:
                ProgressView("Waiting for photo access")
            case .denied:
                AccessExplanationView(isRestricted: false)
            case .restricted:
                AccessExplanationView(isRestricted: true)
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
    let isRestricted: Bool
    @State private var pickedItems: [PhotosPickerItem] = []
    @State private var printBatch: PickedPrintBatch?

    init(isRestricted: Bool = false) {
        self.isRestricted = isRestricted
    }

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text(isRestricted ? "Photo access is restricted" : "Photo access is off")
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text(
                isRestricted
                ? "Photo access is restricted by device settings. "
                    + "You can still choose individual photos to print."
                : "Print Family Photo needs to see your photos so you can choose which ones to print. "
                    + "Allow access to your photos in Settings."
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)

            if !isRestricted {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.borderedProminent)
            }

            PhotosPicker(selection: $pickedItems, maxSelectionCount: 20, matching: .images) {
                Label("Choose Photos…", systemImage: "photo.badge.plus")
            }
            .buttonStyle(.bordered)
        }
        .padding(32)
        .onChange(of: pickedItems) { _, items in
            guard !items.isEmpty else { return }
            printBatch = PickedPrintBatch(items: items)
            pickedItems = []
        }
        .printPreview(item: $printBatch) { batch in
            PrintPreviewView(
                model: PrintPreviewModel { await Self.loadPages(from: batch.items) },
                hostControllerProvider: ActiveWindowPresenter.topViewController
            )
        }
    }

    @MainActor
    private static func loadPages(from items: [PhotosPickerItem]) async -> [PrintPage] {
        var pages: [PrintPage] = []
        pages.reserveCapacity(items.count)
        for (index, item) in items.enumerated() {
            if Task.isCancelled { break }
            guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
            let id = item.itemIdentifier ?? "picked-\(index)-\(UUID().uuidString)"
            if let page = PrintPage.make(id: id, data: data, creation: nil) {
                pages.append(page)
            }
        }
        return pages
    }
}
