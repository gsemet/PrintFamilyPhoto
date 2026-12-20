import SwiftUI
import UIKit

/// Shows each photo as it will be printed, on the chosen paper, one page per photo.
struct PrintPreviewView: View {
    @StateObject private var model: PrintPreviewModel
    @StateObject private var printer = AirPrintPresenter()
    @State private var currentIndex = 0
    @State private var printBanner: String?
    @State private var bannerTask: Task<Void, Never>?
    @Environment(\.dismiss) private var dismiss
    private let onDone: (() -> Void)?
    private weak var hostController: UIViewController?

    /// `onDone` replaces the default dismissal, for a host that is not a SwiftUI sheet (the share extension).
    init(
        model: @autoclosure @escaping () -> PrintPreviewModel,
        hostController: UIViewController? = nil,
        onDone: (() -> Void)? = nil
    ) {
        _model = StateObject(wrappedValue: model())
        self.hostController = hostController
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                Picker("Paper", selection: $model.format) {
                    ForEach(PaperFormat.allCases) { format in
                        Text(format.shortName).tag(format)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                DateOptionsBar(settings: $model.dateSettings)
                    .padding(.horizontal)

                content

                if let printBanner {
                    Label(LocalizedStringKey(printBanner), systemImage: "checkmark.circle.fill")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.green)
                        .transition(.opacity)
                }

                if model.pages.count > 1 {
                    Text("\(min(currentIndex + 1, model.pages.count)) / \(model.pages.count)")
                        .font(.subheadline.weight(.medium).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("page-counter")
                }

                Button {
                    presentPrintSheet()
                } label: {
                    Label("Print", systemImage: "printer").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.pages.isEmpty)
                .padding([.horizontal, .bottom])
            }
            .navigationTitle("Print Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { if let onDone { onDone() } else { dismiss() } }
                }
            }
            .task { await model.load() }
            .onDisappear { bannerTask?.cancel() }
        }
    }

    @ViewBuilder
    private var content: some View {
        if model.isLoading {
            ProgressView().frame(maxHeight: .infinity)
        } else if model.pages.isEmpty {
            ContentUnavailableView("No Photos", systemImage: "photo.on.rectangle.angled")
                .frame(maxHeight: .infinity)
        } else {
            TabView(selection: $currentIndex) {
                ForEach(Array(model.pages.enumerated()), id: \.element.id) { index, page in
                    PagePreview(page: page, format: model.format, settings: model.dateSettings)
                        .padding()
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
    }

    private func presentPrintSheet() {
        printer.present(
            pages: model.pages,
            format: model.format,
            settings: model.dateSettings,
            from: hostController
        ) { completed, error in
            guard completed, error == nil else { return }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            bannerTask?.cancel()
            withAnimation { printBanner = "Sent to printer" }
            bannerTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled else { return }
                withAnimation { printBanner = nil }
            }
        }
    }
}

/// Compact one-row controls for date placement, style, format and time; every change persists as the new default.
private struct DateOptionsBar: View {
    @Binding var settings: DateStampSettings

    var body: some View {
        HStack(spacing: 6) {
            Picker("Vertical position", selection: $settings.verticalPosition) {
                Image(systemName: "arrow.up.to.line").tag(DateVerticalPosition.top)
                Image(systemName: "arrow.down.to.line").tag(DateVerticalPosition.bottom)
            }
            .pickerStyle(.segmented)
            .frame(width: 72)

            // Keep physical left/center/right order consistent in RTL locales (e.g. Arabic).
            Picker("Alignment", selection: $settings.horizontalAlignment) {
                Image(systemName: "text.alignleft").tag(DateHorizontalAlignment.leading)
                Image(systemName: "text.aligncenter").tag(DateHorizontalAlignment.center)
                Image(systemName: "text.alignright").tag(DateHorizontalAlignment.trailing)
            }
            .pickerStyle(.segmented)
            .environment(\.layoutDirection, .leftToRight)
            .frame(width: 102)

            Spacer(minLength: 0)

            Button {
                settings.style = settings.style.next
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "textformat")
                    Text("\(settings.style.number)")
                }
                .font(.caption.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color(.secondarySystemFill), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Date style \(settings.style.number)")

            Button {
                settings.dateFormat = settings.dateFormat.next
            } label: {
                Text(LocalizedStringKey(settings.dateFormat.labelKey))
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color(.secondarySystemFill), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Date format")

            Button {
                settings.includeTime.toggle()
            } label: {
                Image(systemName: settings.includeTime ? "clock.fill" : "clock")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(settings.includeTime ? Color.white : Color.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(
                        settings.includeTime ? Color.accentColor : Color(.secondarySystemFill),
                        in: Capsule()
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Include time")
        }
    }
}

/// Bounded in-memory cache of rendered preview pages so swiping is instant and memory stays low.
@MainActor
private enum PreviewBitmapCache {
    private static let cache: NSCache<NSString, UIImage> = {
        let store = NSCache<NSString, UIImage>()
        store.countLimit = 12
        store.totalCostLimit = 48 * 1024 * 1024
        return store
    }()

    static func image(for key: PreviewRenderKey) -> UIImage? {
        cache.object(forKey: key.cacheKey)
    }

    static func store(_ image: UIImage, for key: PreviewRenderKey) {
        let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        cache.setObject(image, forKey: key.cacheKey, cost: cost)
    }
}

/// Key identifying one rendered preview bitmap so off-screen TabView pages never display stale settings.
private struct PreviewRenderKey: Equatable, Sendable {
    let pageID: String
    let format: PaperFormat
    let settings: DateStampSettings

    var cacheKey: NSString {
        "\(pageID)|\(format.rawValue)|\(settings.verticalPosition.rawValue)|"
            + "\(settings.horizontalAlignment.rawValue)|\(settings.dateFormat.rawValue)|"
            + "\(settings.includeTime)|\(settings.style.rawValue)" as NSString
    }
}

/// A page drawn asynchronously off the main thread with the same `PrintPageDrawer` as the printed one.
private struct PagePreview: View {
    let page: PrintPage
    let format: PaperFormat
    let settings: DateStampSettings
    @State private var displayedImage: UIImage?

    private var pageSize: CGSize { format.size(for: page.image.size) }
    private var renderKey: PreviewRenderKey {
        PreviewRenderKey(pageID: page.id, format: format, settings: settings)
    }

    var body: some View {
        let key = renderKey
        let image = PreviewBitmapCache.image(for: key) ?? displayedImage
        GeometryReader { proxy in
            let scale = min(proxy.size.width / pageSize.width, proxy.size.height / pageSize.height)
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: pageSize.width * scale, height: pageSize.height * scale)
                        .shadow(radius: 3)
                } else {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(.secondarySystemBackground))
                        .frame(width: pageSize.width * scale, height: pageSize.height * scale)
                        .overlay { ProgressView() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel(page.formattedDate(using: settings) ?? "")
        }
        .task(id: key) {
            if let hit = PreviewBitmapCache.image(for: key) {
                displayedImage = hit
                return
            }
            let targetPage = page
            let targetSize = pageSize
            let targetSettings = settings
            let rendered = await Task.detached(priority: .userInitiated) {
                PrintPageDrawer.renderImage(
                    page: targetPage,
                    pageSize: targetSize,
                    settings: targetSettings,
                    scale: PrintPageDrawer.previewScale(for: targetSize)
                )
            }.value
            guard !Task.isCancelled else { return }
            PreviewBitmapCache.store(rendered, for: key)
            displayedImage = rendered
        }
    }
}
