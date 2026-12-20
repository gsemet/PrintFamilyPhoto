import CoreGraphics

/// Where the photo and the date go on a page. Shared by the preview and the printed page.
struct PrintLayout: Equatable {
    let pageRect: CGRect
    /// True when the photo and date are rotated 90 degrees to match the page orientation.
    let isRotated: Bool
    /// Upright canvas in the photo's orientation (`pageSize` swapped when `isRotated` is true).
    let contentRect: CGRect
    /// Area within `contentRect` occupied by the photo (equals `contentRect` except for `.whiteStrip`).
    let photoClipRect: CGRect
    /// Aspect-fill rect of the photo inside `photoClipRect`, centered and clipped to `photoClipRect`.
    let photoRect: CGRect
    /// White strip rect when `settings.style == .whiteStrip`, else `nil`.
    let stripRect: CGRect?
    /// Area inside `contentRect` where the date is drawn.
    let dateRect: CGRect
    let dateAlignment: DateHorizontalAlignment
    let dateFontSize: CGFloat
    /// Full stroke width for outlined styles; half of it extends outside each glyph.
    let dateOutlineWidth: CGFloat

    init(pageSize: CGSize, photoSize: CGSize, settings: DateStampSettings = DateStampSettings()) {
        pageRect = CGRect(origin: .zero, size: pageSize)
        isRotated = Self.shouldRotate(photoSize: photoSize, pageSize: pageSize)

        let contentSize = isRotated
            ? CGSize(width: pageSize.height, height: pageSize.width)
            : pageSize
        contentRect = CGRect(origin: .zero, size: contentSize)

        let shortSide = min(pageSize.width, pageSize.height)
        let margin = shortSide * 0.04
        dateFontSize = shortSide * 0.038
        dateOutlineWidth = dateFontSize * 0.14
        dateAlignment = settings.horizontalAlignment

        if settings.style == .whiteStrip {
            let (strip, clip) = Self.stripAndClip(
                contentSize: contentSize,
                stripHeight: shortSide * 0.088,
                position: settings.verticalPosition
            )
            stripRect = strip
            photoClipRect = clip
            photoRect = Self.fill(photoSize, in: clip)
            dateRect = CGRect(
                x: margin, y: strip.minY,
                width: max(0, contentSize.width - 2 * margin), height: strip.height
            )
        } else {
            stripRect = nil
            photoClipRect = contentRect
            photoRect = Self.fill(photoSize, in: contentRect)
            let dateHeight = dateFontSize * 1.35
            let dateY = (settings.verticalPosition == .top)
                ? margin
                : contentSize.height - margin - dateHeight
            dateRect = CGRect(
                x: margin, y: dateY,
                width: max(0, contentSize.width - 2 * margin), height: dateHeight
            )
        }
    }

    private static func stripAndClip(
        contentSize: CGSize,
        stripHeight: CGFloat,
        position: DateVerticalPosition
    ) -> (strip: CGRect, clip: CGRect) {
        let photoHeight = max(0, contentSize.height - stripHeight)
        switch position {
        case .top:
            return (
                CGRect(x: 0, y: 0, width: contentSize.width, height: stripHeight),
                CGRect(x: 0, y: stripHeight, width: contentSize.width, height: photoHeight)
            )
        case .bottom:
            return (
                CGRect(x: 0, y: photoHeight, width: contentSize.width, height: stripHeight),
                CGRect(x: 0, y: 0, width: contentSize.width, height: photoHeight)
            )
        }
    }

    /// True when the photo is non-square and its orientation differs from the page's.
    static func shouldRotate(photoSize: CGSize, pageSize: CGSize) -> Bool {
        guard photoSize.width > 0, photoSize.height > 0,
              pageSize.width > 0, pageSize.height > 0,
              photoSize.width != photoSize.height,
              pageSize.width != pageSize.height else {
            return false
        }
        return (photoSize.width > photoSize.height) != (pageSize.width > pageSize.height)
    }

    /// The smallest rect with the photo's aspect ratio that fills `area` edge-to-edge, centered.
    static func fill(_ size: CGSize, in area: CGRect) -> CGRect {
        guard size.width > 0, size.height > 0 else { return area }
        let scale = max(area.width / size.width, area.height / size.height)
        let filled = CGSize(width: size.width * scale, height: size.height * scale)
        return CGRect(
            x: area.midX - filled.width / 2,
            y: area.midY - filled.height / 2,
            width: filled.width,
            height: filled.height
        )
    }
}
