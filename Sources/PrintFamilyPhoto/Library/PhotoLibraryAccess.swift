import Photos

/// The photo library authorization states the app cares about.
enum PhotoAccessStatus: Equatable {
    case notDetermined
    case restricted
    case denied
    case limited
    case authorized
}

/// What the app shows for a given authorization state.
enum AccessScreen: Equatable {
    case request
    case denied
    case restricted
    case grid
    case limitedGrid
}

extension PhotoAccessStatus {
    var screen: AccessScreen {
        switch self {
        case .notDetermined: return .request
        case .denied: return .denied
        case .restricted: return .restricted
        case .limited: return .limitedGrid
        case .authorized: return .grid
        }
    }
}

/// Seam over PhotoKit authorization so the state handling can be tested with a fake.
@MainActor
protocol PhotoAuthorizing {
    func currentStatus() -> PhotoAccessStatus
    func requestAccess() async -> PhotoAccessStatus
}

struct PhotoKitAuthorizer: PhotoAuthorizing {
    func currentStatus() -> PhotoAccessStatus {
        Self.map(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    func requestAccess() async -> PhotoAccessStatus {
        Self.map(await PHPhotoLibrary.requestAuthorization(for: .readWrite))
    }

    private static func map(_ status: PHAuthorizationStatus) -> PhotoAccessStatus {
        switch status {
        case .notDetermined: return .notDetermined
        case .restricted: return .restricted
        case .denied: return .denied
        case .limited: return .limited
        case .authorized: return .authorized
        @unknown default: return .denied
        }
    }
}

@MainActor
final class PhotoAccessModel: ObservableObject {
    @Published private(set) var status: PhotoAccessStatus
    private let authorizer: PhotoAuthorizing

    init(authorizer: PhotoAuthorizing = PhotoKitAuthorizer()) {
        self.authorizer = authorizer
        self.status = authorizer.currentStatus()
    }

    var screen: AccessScreen { status.screen }

    /// Re-reads the status, for example when the app returns from Settings.
    func refresh() {
        status = authorizer.currentStatus()
    }

    /// Asks the system for access while the status is still undetermined.
    func requestIfNeeded() async {
        refresh()
        if status == .notDetermined {
            status = await authorizer.requestAccess()
        }
    }
}
