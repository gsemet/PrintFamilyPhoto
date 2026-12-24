import Photos
import SwiftUI
import UIKit

/// Photos fitted to the screen, one per page: swipe to see the previous or the next one of the grid.
/// The toolbar's Print button prints the one shown.
struct FullScreenPhotoView: View {
    let photos: PHFetchResult<PHAsset>
    let onShow: (PhotoInGrid) -> Void
    let onPrint: (PhotoItem) -> Void
    @State private var pager: PhotoPager

    /// `onShow` is called each time the user swipes to another photo.
    init(
        opened: PhotoInGrid,
        onShow: @escaping (PhotoInGrid) -> Void,
        onPrint: @escaping (PhotoItem) -> Void
    ) {
        photos = opened.photos
        self.onShow = onShow
        self.onPrint = onPrint
        _pager = State(initialValue: PhotoPager(count: opened.photos.count, index: opened.index))
    }

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            PhotoPageView(photos: photos, pager: pager) { page in
                pager.show(page)
                onShow(PhotoInGrid(photos: photos, index: page))
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    onPrint(PhotoItem(asset: photos.object(at: pager.index)))
                } label: {
                    Image(systemName: "printer")
                }
                .accessibilityLabel("Print")
            }
        }
    }
}

/// UIKit's page controller: it only keeps the displayed page and its neighbours, whatever the number of photos.
private struct PhotoPageView: UIViewControllerRepresentable {
    let photos: PHFetchResult<PHAsset>
    let pager: PhotoPager
    let onShow: (Int) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(photos: photos, pager: pager, onShow: onShow) }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let controller = UIPageViewController(
            transitionStyle: .scroll,
            navigationOrientation: .horizontal,
            options: [.interPageSpacing: 20]
        )
        controller.dataSource = context.coordinator
        controller.delegate = context.coordinator
        controller.setViewControllers([context.coordinator.page(pager.index)], direction: .forward, animated: false)
        return controller
    }

    func updateUIViewController(_ controller: UIPageViewController, context: Context) {
        context.coordinator.onShow = onShow
    }

    @MainActor
    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        private let photos: PHFetchResult<PHAsset>
        private let pager: PhotoPager
        var onShow: (Int) -> Void

        init(photos: PHFetchResult<PHAsset>, pager: PhotoPager, onShow: @escaping (Int) -> Void) {
            self.photos = photos
            self.pager = pager
            self.onShow = onShow
        }

        func page(_ index: Int) -> UIViewController {
            PhotoPageController(index: index, asset: photos.object(at: index))
        }

        private func page(_ step: Int, from controller: UIViewController) -> UIViewController? {
            (controller as? PhotoPageController).flatMap { pager.page(step, from: $0.index) }.map(page)
        }

        func pageViewController(_ pageViewController: UIPageViewController,
                                viewControllerBefore viewController: UIViewController) -> UIViewController? {
            page(-1, from: viewController)
        }

        func pageViewController(_ pageViewController: UIPageViewController,
                                viewControllerAfter viewController: UIViewController) -> UIViewController? {
            page(1, from: viewController)
        }

        func pageViewController(_ pageViewController: UIPageViewController, didFinishAnimating finished: Bool,
                                previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
            guard completed,
                  let shown = pageViewController.viewControllers?.first as? PhotoPageController else { return }
            onShow(shown.index)
        }
    }
}

private final class PhotoPageController: UIHostingController<PhotoPage> {
    let index: Int

    init(index: Int, asset: PHAsset) {
        self.index = index
        super.init(rootView: PhotoPage(loader: FullScreenPhotoLoader(asset: asset)))
        view.backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// Loads one photo as soon as its page exists, so that a neighbour is ready before the swipe, and stops when
/// the page goes away.
@MainActor
private final class FullScreenPhotoLoader: ObservableObject {
    enum LoadState {
        case loading
        case loaded(UIImage)
        case failed
    }

    @Published private(set) var state = LoadState.loading
    private let asset: PHAsset
    private var task: Task<Void, Never>?

    init(asset: PHAsset) {
        self.asset = asset
        load()
    }

    deinit { task?.cancel() }

    func load() {
        state = .loading
        task?.cancel()
        task = Task { [weak self, asset] in
            let image = await PhotoImageLoader.image(for: asset, maxSide: 2048)
            guard !Task.isCancelled else { return }
            self?.state = image.map(LoadState.loaded) ?? .failed
        }
    }
}

/// A photo fitted to the screen, with retry on load failure.
private struct PhotoPage: View {
    @ObservedObject var loader: FullScreenPhotoLoader

    var body: some View {
        Group {
            switch loader.state {
            case .loading:
                ProgressView()
            case .loaded(let image):
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            case .failed:
                ContentUnavailableView {
                    Label("Unable to Load Photo", systemImage: "exclamationmark.triangle")
                } actions: {
                    Button("Try Again") { loader.load() }
                        .buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
