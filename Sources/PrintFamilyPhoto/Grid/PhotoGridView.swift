import Photos
import SwiftUI

/// The root Photos-like grid wrapped in its own navigation stack.
struct PhotoGridView: View {
    var body: some View {
        NavigationStack {
            PhotoGridContentView(collection: nil, defaultTitle: "Photos")
        }
    }
}

/// Reusable 3-column photo grid for either the whole library or a single Photos collection.
struct PhotoGridContentView: View {
    @StateObject private var model: PhotoGridModel
    @State private var openedItem: PhotoItem?
    @State private var printItems: [PhotoItem]?
    private let defaultTitle: String
    private let localizeDefaultTitle: Bool

    init(collection: PHAssetCollection? = nil, defaultTitle: String = "Photos") {
        _model = StateObject(wrappedValue: PhotoGridModel(collection: collection))
        self.defaultTitle = defaultTitle
        self.localizeDefaultTitle = (collection == nil)
    }

    var body: some View {
        PhotoCollectionGridView(
            fetchResult: model.fetchResult,
            selection: model.selection,
            onOpen: { openedItem = $0 },
            onToggle: { model.selection.toggle($0) }
        )
        .ignoresSafeArea(edges: .horizontal)
        .navigationTitle(navigationTitleText)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $openedItem) { item in
            FullScreenPhotoView(item: item) { printItems = [item] }
        }
        .toolbar { toolbarContent }
        .toolbar(model.selection.isSelecting ? .hidden : .visible, for: .tabBar)
        .sheet(isPresented: Binding(get: { printItems != nil }, set: { if !$0 { printItems = nil } })) {
            if let printItems {
                PrintPreviewView(model: PrintPreviewModel(assets: printItems.map(\.asset)))
            }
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
        ToolbarItem(placement: .topBarTrailing) {
            if model.selection.isSelecting {
                Button("Cancel") { model.selection.cancel() }
            } else {
                Button("Select") { model.selection.beginSelecting() }
            }
        }
        ToolbarItemGroup(placement: .bottomBar) {
            if model.selection.isSelecting {
                Spacer()
                Button {
                    printItems = model.selectedItems
                } label: {
                    Label("Print", systemImage: "printer")
                }
                .disabled(!model.selection.canPrint)
            }
        }
    }
}
