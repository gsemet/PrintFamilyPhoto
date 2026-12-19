import SwiftUI

/// Shows each photo as it will be printed, on the chosen paper, one page per photo.
struct PrintPreviewView: View {
    @StateObject private var model: PrintPreviewModel
    @Environment(\.dismiss) private var dismiss
    private let printer = AirPrintPresenter()
    private let onDone: (() -> Void)?

    /// `onDone` replaces the default dismissal, for a host that is not a SwiftUI sheet (the share extension).
    init(model: @autoclosure @escaping () -> PrintPreviewModel, onDone: (() -> Void)? = nil) {
        _model = StateObject(wrappedValue: model())
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Paper", selection: $model.format) {
                    ForEach(PaperFormat.allCases) { format in
                        Text(format.shortName).tag(format)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                content
                Button {
                    printer.present(pages: model.pages, format: model.format)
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
            TabView {
                ForEach(model.pages) { page in
                    PagePreview(page: page, format: model.format).padding()
                }
            }
            .tabViewStyle(.page)
        }
    }
}

/// A page drawn with the same `PrintLayout` as the printed one, scaled to fit the screen.
private struct PagePreview: View {
    let page: PrintPage
    let format: PaperFormat

    var body: some View {
        GeometryReader { proxy in
            let layout = PrintLayout(pageSize: format.size, photoSize: page.image.size)
            let scale = min(proxy.size.width / format.size.width, proxy.size.height / format.size.height)
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Color.white).shadow(radius: 3)
                Image(uiImage: page.image)
                    .resizable()
                    .frame(width: layout.photoRect.width * scale, height: layout.photoRect.height * scale)
                    .offset(x: layout.photoRect.minX * scale, y: layout.photoRect.minY * scale)
                if let text = page.dateText {
                    Text(text)
                        .font(.system(size: layout.dateFontSize * scale))
                        .foregroundStyle(Color.black)
                        .frame(width: layout.dateRect.width * scale, height: layout.dateRect.height * scale)
                        .offset(x: layout.dateRect.minX * scale, y: layout.dateRect.minY * scale)
                }
            }
            .frame(width: format.size.width * scale, height: format.size.height * scale)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
