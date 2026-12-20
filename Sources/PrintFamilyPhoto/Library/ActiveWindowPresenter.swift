import UIKit

/// Resolves the topmost view controller on the currently active foreground window scene.
/// Lives in the main app target only (`UIApplication.shared` is unavailable in app extensions).
@MainActor
enum ActiveWindowPresenter {
    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let activeScene = scenes.first { $0.activationState == .foregroundActive }
            ?? scenes.first { $0.activationState == .foregroundInactive }
            ?? scenes.first
        let keyWindow = activeScene?.windows.first(where: \.isKeyWindow) ?? activeScene?.windows.first
        guard var top = keyWindow?.rootViewController else { return nil }
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }
}
