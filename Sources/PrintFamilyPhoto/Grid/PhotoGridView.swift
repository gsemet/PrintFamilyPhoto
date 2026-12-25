import Photos
import SwiftUI
import UIKit

private struct PrintBatch: Identifiable {
    let id = UUID()
    let items: [PhotoItem]
}

/// The root Photos-like grid wrapped in its own navigation stack.
struct PhotoGridView: View {
    let isLimitedAccess: Bool

    init(isLimitedAccess: Bool = false) {
        self.isLimitedAccess = isLimitedAccess
    }

    var body: some View {
        NavigationStack {
            PhotoGridContentView(collection: nil, defaultTitle: "Photos", isLimitedAccess: isLimitedAccess)
        }
    }
}

/// Reusable 3-column photo grid for either the whole library or a single Photos collection.
struct PhotoGridContentView: View {
    @StateObject private var model: PhotoGridModel
    @State private var opened: PhotoInGrid?
    /// The photo the user last swiped to in full screen: the grid scrolls to it.
    @State private var revealed: PhotoInGrid?
    @State private var printBatch: PrintBatch?
    @State private var showingAbout = false
    @State private var visibleDateLabel: String?
    private let defaultTitle: String
    private let localizeDefaultTitle: Bool
    private let isLimitedAccess: Bool

    init(collection: PHAssetCollection? = nil, defaultTitle: String = "Photos", isLimitedAccess: Bool = false) {
        _model = StateObject(wrappedValue: PhotoGridModel(collection: collection))
        self.defaultTitle = defaultTitle
        self.localizeDefaultTitle = (collection == nil)
        self.isLimitedAccess = isLimitedAccess
    }

    var body: some View {
        VStack(spacing: 0) {
            if isLimitedAccess {
                LimitedAccessBanner()
            }
            if model.isEmpty {
                ContentUnavailableView("No Photos", systemImage: "photo.on.rectangle.angled")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                PhotoCollectionGridView(
                    fetchResult: model.fetchResult,
                    selection: model.selection,
                    revealed: revealed,
                    onOpen: {
                        revealed = nil
                        opened = $0
                    },
                    onToggle: { model.selection.toggle($0) },
                    onVisibleDateChange: { visibleDateLabel = $0 }
                )
                .overlay(alignment: .topLeading) {
                    if let visibleDateLabel {
                        Text(visibleDateLabel)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                            .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                            .padding(.top, 8)
                            .padding(.leading, 12)
                            .allowsHitTesting(false)
                    }
                }
            }
        }
        .navigationTitle(navigationTitleText)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $opened) { photo in
            FullScreenPhotoView(
                opened: photo,
                onShow: { revealed = $0 },
                onPrint: { printBatch = PrintBatch(items: [$0]) }
            )
        }
        .toolbar { toolbarContent }
        .toolbar(model.selection.isSelecting ? .hidden : .visible, for: .tabBar)
        .printPreview(item: $printBatch) { batch in
            PrintPreviewView(
                model: PrintPreviewModel(assets: batch.items.map(\.asset)),
                hostControllerProvider: ActiveWindowPresenter.topViewController
            )
        }
        .sheet(isPresented: $showingAbout) {
            AboutView()
        }
    }

    private var navigationTitleText: Text {
        guard model.selection.isSelecting else {
            return localizeDefaultTitle ? Text(LocalizedStringKey(defaultTitle)) : Text(defaultTitle)
        }
        switch model.selection.count {
        case 0: return Text("Select Items")
        case 1: return Text("1 Photo Selected")
        default: return Text("\(model.selection.count) Photos Selected")
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if localizeDefaultTitle && !model.selection.isSelecting {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    showingAbout = true
                } label: {
                    Image(systemName: "info.circle")
                }
                .accessibilityLabel("About")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            if model.selection.isSelecting {
                Button("Cancel") { model.selection.cancel() }
            } else {
                Button("Select") { model.selection.beginSelecting() }
                    .disabled(model.isEmpty)
            }
        }
        ToolbarItemGroup(placement: .bottomBar) {
            if model.selection.isSelecting {
                Spacer()
                Button {
                    printBatch = PrintBatch(items: model.selectedItems)
                } label: {
                    Label("Print", systemImage: "printer")
                }
                .disabled(!model.selection.canPrint)
            }
        }
    }
}
