import SwiftUI

/// Displays Photos smart albums, shared albums, and user albums in a 2-column visual grid.
struct PhotoCollectionsView: View {
    let isLimitedAccess: Bool
    @StateObject private var model = PhotoCollectionsModel()

    init(isLimitedAccess: Bool = false) {
        self.isLimitedAccess = isLimitedAccess
    }

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isLimitedAccess {
                    LimitedAccessBanner()
                }
                Group {
                    if model.isLoading {
                        ProgressView()
                    } else if model.sections.isEmpty {
                        ContentUnavailableView("No Collections", systemImage: "rectangle.stack")
                    } else {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 24) {
                                ForEach(model.sections) { section in
                                    sectionView(section)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle("Collections")
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: PhotoCollectionItem.self) { item in
                PhotoGridContentView(
                    collection: item.collection,
                    defaultTitle: item.title,
                    isLimitedAccess: isLimitedAccess
                )
            }
            .task {
                if model.isLoading { model.reload() }
            }
        }
    }

    private func sectionView(_ section: PhotoCollectionSection<PhotoCollectionItem>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(LocalizedStringKey(section.kind.titleKey))
                .font(.title3.bold())
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(section.items) { item in
                    NavigationLink(value: item) {
                        CollectionCardView(item: item)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// One collection card: rounded square cover photo, title and photo count.
private struct CollectionCardView: View {
    let item: PhotoCollectionItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PhotoThumbnailView(asset: item.coverAsset)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(item.title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
            Text("\(item.count)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
