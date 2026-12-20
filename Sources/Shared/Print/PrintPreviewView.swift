import SwiftUI
import UIKit

/// Shows each photo as it will be printed, on the chosen paper, one page per photo.
struct PrintPreviewView: View {
    @StateObject private var model: PrintPreviewModel
    @StateObject private var printer = AirPrintPresenter()
    @State private var currentIndex = 0
    @State private var printBanner: String?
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
        }
    }

    @ViewBuilder
    private var content: some View {
        if model.isLoading {
            ProgressView().frame(maxHeight: .infinity)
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
            withAnimation { printBanner = "Sent to printer" }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3))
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

            Picker("Alignment", selection: $settings.horizontalAlignment) {
                Image(systemName: "text.alignleft").tag(DateHorizontalAlignment.leading)
                Image(systemName: "text.aligncenter").tag(DateHorizontalAlignment.center)
                Image(systemName: "text.alignright").tag(DateHorizontalAlignment.trailing)
            }
            .pickerStyle(.segmented)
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

/// Key identifying one rendered preview bitmap so off-screen TabView pages never display stale settings.
private struct PreviewRenderKey: Equatable {
    let pageID: String
    let format: PaperFormat
    let settings: DateStampSettings
}

/// A page drawn with the same `PrintPageDrawer` as the printed one, scaled to fit the screen.
private struct PagePreview: View {
    let page: PrintPage
    let format: PaperFormat
    let settings: DateStampSettings
    @State private var cached: (key: PreviewRenderKey, image: UIImage)?

    private var pageSize: CGSize { format.size(for: page.image.size) }
    private var renderKey: PreviewRenderKey {
        PreviewRenderKey(pageID: page.id, format: format, settings: settings)
    }

    var body: some View {
        let key = renderKey
        let image = cached.flatMap { $0.key == key ? $0.image : nil } ?? render()
        GeometryReader { proxy in
            let scale = min(proxy.size.width / pageSize.width, proxy.size.height / pageSize.height)
            Image(uiImage: image)
                .resizable()
                .frame(width: pageSize.width * scale, height: pageSize.height * scale)
                .shadow(radius: 3)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel(page.formattedDate(using: settings) ?? "")
        }
        .task(id: key) {
            if cached?.key != key {
                cached = (key, render())
            }
        }
    }

    private func render() -> UIImage {
        PrintPageDrawer.renderImage(
            page: page,
            pageSize: pageSize,
            settings: settings,
            scale: PrintPageDrawer.previewScale(for: pageSize)
        )
    }
}
