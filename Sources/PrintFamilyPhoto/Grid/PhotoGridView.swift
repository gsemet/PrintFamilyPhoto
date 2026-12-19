import SwiftUI

/// The Photos-like grid: whole library, newest at the bottom, 3 columns with 1 pt spacing.
struct PhotoGridView: View {
    @StateObject private var model = PhotoGridModel()
    @State private var printItems: [PhotoItem]?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 1), count: 3)

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 1) {
                        ForEach(model.items) { item in
                            cell(for: item)
                        }
                    }
                }
                .onAppear {
                    if let last = model.items.last { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
            .navigationTitle(model.selection.title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: PhotoItem.self) { item in
                FullScreenPhotoView(item: item) { printItems = [item] }
            }
            .toolbar { toolbarContent }
        }
        .sheet(isPresented: Binding(get: { printItems != nil }, set: { if !$0 { printItems = nil } })) {
            if let printItems {
                PrintPreviewView(model: PrintPreviewModel(assets: printItems.map(\.asset)))
            }
        }
    }

    @ViewBuilder
    private func cell(for item: PhotoItem) -> some View {
        if model.selection.isSelecting {
            Button { model.selection.toggle(item.id) } label: {
                PhotoThumbnailView(asset: item.asset, isSelected: model.selection.isSelected(item.id))
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink(value: item) {
                PhotoThumbnailView(asset: item.asset, isSelected: nil)
            }
            .buttonStyle(.plain)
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
