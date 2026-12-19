import CoreGraphics

/// Where the photo and the date go on a page. Shared by the preview and the printed page.
struct PrintLayout: Equatable {
    let pageRect: CGRect
    let photoRect: CGRect
    let dateRect: CGRect
    let dateFontSize: CGFloat

    init(pageSize: CGSize, photoSize: CGSize) {
        let margin = pageSize.width * 0.06
        let fontSize = pageSize.width * 0.028
        let dateHeight = fontSize * 1.4
        let dateTop = pageSize.height - margin * 0.6 - dateHeight

        pageRect = CGRect(origin: .zero, size: pageSize)
        dateFontSize = fontSize
        dateRect = CGRect(x: margin, y: dateTop, width: pageSize.width - 2 * margin, height: dateHeight)

        let area = CGRect(x: margin, y: margin,
                          width: pageSize.width - 2 * margin,
                          height: dateTop - fontSize * 0.5 - margin)
        photoRect = Self.fit(photoSize, in: area)
    }

    /// The largest rect with the photo's aspect ratio that fits whole inside `area`, centered.
    static func fit(_ size: CGSize, in area: CGRect) -> CGRect {
        guard size.width > 0, size.height > 0 else { return area }
        let scale = min(area.width / size.width, area.height / size.height)
        let fitted = CGSize(width: size.width * scale, height: size.height * scale)
        return CGRect(x: area.midX - fitted.width / 2, y: area.midY - fitted.height / 2,
                      width: fitted.width, height: fitted.height)
    }
}
