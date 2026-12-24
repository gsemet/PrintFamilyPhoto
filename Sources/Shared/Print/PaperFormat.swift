import CoreGraphics
import Foundation

/// The paper formats the user can print on. Sizes are in points (1 in = 72 pt).
enum PaperFormat: String, CaseIterable, Identifiable {
    case tenByFifteen
    case thirteenByEighteen
    case a4Paper

    var id: String { rawValue }

    var name: String {
        switch self {
        case .tenByFifteen: return "10x15 cm (4x6 in)"
        case .thirteenByEighteen: return "13x18 cm"
        case .a4Paper: return "A4"
        }
    }

    /// Short name for a segmented picker.
    var shortName: String {
        switch self {
        case .tenByFifteen: return "10x15"
        case .thirteenByEighteen: return "13x18"
        case .a4Paper: return "A4"
        }
    }

    /// Portrait size in points.
    var size: CGSize {
        switch self {
        case .tenByFifteen: return CGSize(width: 4 * 72, height: 6 * 72)
        case .thirteenByEighteen: return CGSize(width: Self.pt(13), height: Self.pt(18))
        case .a4Paper: return CGSize(width: Self.pt(21), height: Self.pt(29.7))
        }
    }

    /// Paper size oriented to match `photoSize` (landscape for landscape photos, portrait otherwise).
    func size(for photoSize: CGSize) -> CGSize {
        guard photoSize.width > photoSize.height else { return size }
        return CGSize(width: size.height, height: size.width)
    }

    static func pt(_ centimeters: CGFloat) -> CGFloat { centimeters * 72 / 2.54 }

    static let defaultsKey = "pfp.paper.format"

    static func loadDefault(from defaults: UserDefaults = SharedSettings.store) -> PaperFormat {
        defaults.string(forKey: defaultsKey).flatMap(PaperFormat.init(rawValue:)) ?? .tenByFifteen
    }

    func saveAsDefault(to defaults: UserDefaults = SharedSettings.store) {
        defaults.set(rawValue, forKey: Self.defaultsKey)
    }
}
