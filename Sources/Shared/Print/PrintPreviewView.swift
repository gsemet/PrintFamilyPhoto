import SwiftUI
import UIKit

/// Shows each photo as it will be printed, on the chosen paper, one page per photo.
struct PrintPreviewView: View {
    @StateObject private var model: PrintPreviewModel
    @StateObject private var printer = AirPrintPresenter()
    @State private var printBanner: String?
    @State private var printErrorMessage: String?
    @State private var bannerTask: Task<Void, Never>?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    private let onDone: (() -> Void)?
    private weak var hostController: UIViewController?
    private let hostControllerProvider: (@MainActor () -> UIViewController?)?

    /// `onDone` replaces the default dismissal, for a host that is not a SwiftUI sheet (the share extension).
    init(
        model: @autoclosure @escaping () -> PrintPreviewModel,
        hostController: UIViewController? = nil,
        hostControllerProvider: (@MainActor () -> UIViewController?)? = nil,
        onDone: (() -> Void)? = nil
    ) {
        _model = StateObject(wrappedValue: model())
        self.hostController = hostController
        self.hostControllerProvider = hostControllerProvider
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            Group {
                if verticalSizeClass == .compact {
                    compactLandscapeBody
                } else {
                    regularBody
                }
            }
            .navigationTitle("Print Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") {
                        model.endPrintRequest()
                        if let onDone { onDone() } else { dismiss() }
                    }
                }
            }
            .alert(
                "Printing failed",
                isPresented: Binding(
                    get: { printErrorMessage != nil },
                    set: { if !$0 { printErrorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { printErrorMessage = nil }
            } message: {
                Text(printErrorMessage ?? "")
            }
            .task {
                await model.load()
                await model.removeUnreadablePages()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { model.reloadSettings() }
            }
            .onChange(of: model.isReadyToPrint) { _, isReady in
                guard isReady else { return }
                model.endPrintRequest()
                presentPrintSheet()
            }
            .onDisappear { bannerTask?.cancel() }
        }
    }

    private var regularBody: some View {
        VStack(spacing: 10) {
            paperPicker
                .frame(maxWidth: 560)
                .padding(.horizontal)

            DateOptionsBar(settings: $model.dateSettings)
                .frame(maxWidth: 560)

            content

            bannerAndCounter

            printButton
                .frame(maxWidth: 560)
                .padding([.horizontal, .bottom])
        }
    }

    private var compactLandscapeBody: some View {
        HStack(spacing: 12) {
            content
            VStack(spacing: 10) {
                paperPicker
                DateOptionsBar(settings: $model.dateSettings)
                Spacer(minLength: 0)
                bannerAndCounter
                printButton
            }
            .frame(maxWidth: 320)
            .padding([.trailing, .vertical], 10)
        }
    }

    private var paperPicker: some View {
        Picker("Paper", selection: $model.format) {
            ForEach(PaperFormat.allCases) { format in
                Text(format.shortName).tag(format)
            }
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder
    private var bannerAndCounter: some View {
        if let printBanner {
            Label(LocalizedStringKey(printBanner), systemImage: "checkmark.circle.fill")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.green)
                .transition(.opacity)
        }

        if model.pages.count > 1 {
            Text("\(model.currentIndex + 1) / \(model.pages.count)")
                .font(.subheadline.weight(.medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("page-counter")
        }
    }

    private var printButton: some View {
        Button {
            model.requestPrint()
        } label: {
            Label {
                Text("Print")
            } icon: {
                if model.isPrintPending { ProgressView() } else { Image(systemName: "printer") }
            }
            .font(.title3.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            // The style adds 7 points above and below: 54 points in all, more with a larger text size.
            .frame(maxWidth: .infinity, minHeight: 40)
        }
        .buttonStyle(.borderedProminent)
        .disabled(model.pages.isEmpty || model.isPrintPending)
    }

    @ViewBuilder
    private var content: some View {
        if model.isLoading {
            ProgressView().frame(maxHeight: .infinity)
        } else if model.pages.isEmpty {
            ContentUnavailableView("No Photos", systemImage: "photo.on.rectangle.angled")
                .frame(maxHeight: .infinity)
        } else {
            TabView(selection: $model.currentPageID) {
                ForEach(model.pages) { page in
                    PagePreview(page: page, format: model.format, settings: model.dateSettings)
                        .padding()
                        .tag(Optional(page.id))
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .task(id: model.currentPageID) { await model.prepareNeighbours(of: model.currentIndex) }
        }
    }

    private func presentPrintSheet() {
        let presenterHost = hostController ?? hostControllerProvider?()
        printer.present(
            pages: model.pages,
            format: model.format,
            settings: model.dateSettings,
            from: presenterHost
        ) { completed, error in
            if let error {
                let nsError = error as NSError
                let isCancelled = nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError
                if !isCancelled {
                    printErrorMessage = error.localizedDescription
                }
                return
            }
            guard completed else { return }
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

/// Horizontally scrollable controls for date placement, style, format and time; every change persists.
private struct DateOptionsBar: View {
    @Binding var settings: DateStampSettings

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Picker("Vertical position", selection: $settings.verticalPosition) {
                    Image(systemName: "arrow.up.to.line").tag(DateVerticalPosition.top)
                    Image(systemName: "arrow.down.to.line").tag(DateVerticalPosition.bottom)
                }
                .pickerStyle(.segmented)
                .frame(minWidth: 76)

                // Keep physical left/center/right order consistent in RTL locales (e.g. Arabic).
                Picker("Alignment", selection: $settings.horizontalAlignment) {
                    Image(systemName: "text.alignleft").tag(DateHorizontalAlignment.leading)
                    Image(systemName: "text.aligncenter").tag(DateHorizontalAlignment.center)
                    Image(systemName: "text.alignright").tag(DateHorizontalAlignment.trailing)
                }
                .pickerStyle(.segmented)
                .environment(\.layoutDirection, .leftToRight)
                .frame(minWidth: 108)

                Button {
                    settings.style = settings.style.next
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "textformat")
                        Text("\(settings.style.number)")
                    }
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemFill), in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Date style \(settings.style.number)")

                Button {
                    settings.dateFormat = settings.dateFormat.next
                } label: {
                    Text(LocalizedStringKey(settings.dateFormat.labelKey))
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color(.secondarySystemFill), in: Capsule())
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Date format")

                Button {
                    settings.includeTime.toggle()
                } label: {
                    Image(systemName: settings.includeTime ? "clock.fill" : "clock")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(settings.includeTime ? Color.white : Color.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            settings.includeTime ? Color.accentColor : Color(.secondarySystemFill),
                            in: Capsule()
                        )
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Include time")
            }
            .padding(.horizontal)
        }
    }
}

/// Bounded in-memory cache of rendered preview pages, tighter inside app extensions to stay under Jetsam limits.
@MainActor
private enum PreviewBitmapCache {
    private static let cache: NSCache<NSString, UIImage> = {
        let store = NSCache<NSString, UIImage>()
        let isExtension = Bundle.main.bundlePath.hasSuffix(".appex")
        store.countLimit = isExtension ? 3 : 12
        store.totalCostLimit = (isExtension ? 12 : 48) * 1024 * 1024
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

    private var pageSize: CGSize { format.size(for: page.imageSize) }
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
