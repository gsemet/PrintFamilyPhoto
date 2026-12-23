import CoreText
import UIKit

private struct DateLineMetrics {
    let line: CTLine
    let position: CGPoint
    let lineWidth: CGFloat
    let ascent: CGFloat
    let descent: CGFloat
    let fontSize: CGFloat
}

/// Draws a `PrintPage` using `PrintLayout`. Used by both the AirPrint renderer and the preview.
enum PrintPageDrawer {
    /// Print resolution scale (300 DPI expressed over 72 pt/in).
    static let printScale: CGFloat = 300.0 / 72.0

    /// Draws the photo (rotated 90 degrees when needed) and the styled date according to `settings`.
    static func draw(
        page: PrintPage,
        in pageRect: CGRect,
        settings: DateStampSettings = DateStampSettings(),
        context: CGContext,
        maxPixelSize: Int? = nil
    ) {
        let staged = page.stagedImage()
        let layout = PrintLayout(pageSize: pageRect.size, photoSize: staged?.size ?? page.imageSize, settings: settings)

        context.saveGState()
        context.translateBy(x: pageRect.minX, y: pageRect.minY)
        context.clip(to: CGRect(origin: .zero, size: pageRect.size))

        if layout.isRotated {
            context.translateBy(x: pageRect.width, y: 0)
            context.rotate(by: .pi / 2)
        }

        context.saveGState()
        context.clip(to: layout.photoClipRect)
        autoreleasepool {
            if let image = staged ?? page.loadImage(maxPixelSize: maxPixelSize) {
                UIGraphicsPushContext(context)
                image.draw(in: layout.photoRect)
                UIGraphicsPopContext()
            }
        }
        context.restoreGState()

        if let stripRect = layout.stripRect {
            context.setFillColor(UIColor.white.cgColor)
            context.fill(stripRect)
        }

        if let text = page.formattedDate(using: settings), !text.isEmpty {
            drawDate(text, locale: page.locale, layout: layout, style: settings.style, context: context)
        }
        context.restoreGState()
    }

    /// Renders a page into an image at the given scale (defaults to 300 DPI).
    static func renderImage(
        page: PrintPage,
        pageSize: CGSize,
        settings: DateStampSettings = DateStampSettings(),
        scale: CGFloat = printScale
    ) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let maxPixelSide = Int(ceil(max(pageSize.width, pageSize.height) * scale))
        return UIGraphicsImageRenderer(size: pageSize, format: format).image { rendererContext in
            let rect = CGRect(origin: .zero, size: pageSize)
            UIColor.white.setFill()
            rendererContext.fill(rect)
            draw(
                page: page,
                in: rect,
                settings: settings,
                context: rendererContext.cgContext,
                maxPixelSize: maxPixelSide
            )
        }
    }

    /// Scale suitable for on-screen preview: crisp on Retina while staying within share-extension memory limits.
    static func previewScale(for pageSize: CGSize, maxPixelSide: CGFloat = 1600) -> CGFloat {
        let longest = max(pageSize.width, pageSize.height)
        guard longest > 0 else { return 1 }
        return min(printScale, maxPixelSide / longest)
    }

    private static func drawDate(
        _ rawText: String,
        locale: Locale,
        layout: PrintLayout,
        style: DateRenderStyle,
        context: CGContext
    ) {
        let text = (style == .vintageAmber) ? rawText.uppercased(with: locale) : rawText
        let metrics = measureFittedLine(text: text, layout: layout, style: style)

        context.saveGState()
        context.setShouldAntialias(true)
        context.setShouldSmoothFonts(true)

        switch style {
        case .whiteShadow:
            drawShadowedText(metrics, color: .white, shadowColor: UIColor.black.withAlphaComponent(0.75),
                             context: context)
        case .whiteDarkOutline:
            drawOutlinedText(metrics, fill: .white, stroke: UIColor.black.withAlphaComponent(0.75),
                             strokeWidth: layout.dateOutlineWidth, context: context)
        case .vintageAmber:
            let amber = UIColor(red: 1.0, green: 0.68, blue: 0.23, alpha: 1.0)
            let glow = UIColor(red: 0.28, green: 0.08, blue: 0.0, alpha: 0.85)
            drawShadowedText(metrics, color: amber, shadowColor: glow, context: context)
        case .editorialSerif:
            let offWhite = UIColor(red: 0.99, green: 0.984, blue: 0.968, alpha: 1.0)
            drawShadowedText(metrics, color: offWhite, shadowColor: UIColor.black.withAlphaComponent(0.75),
                             context: context)
        case .frostedPill:
            drawFrostedPill(metrics, context: context)
        case .whiteStrip:
            drawFilledLine(metrics.line, at: metrics.position,
                           color: UIColor(white: 0.22, alpha: 1.0), context: context)
        }
        context.restoreGState()
    }

    private static func measureFittedLine(
        text: String,
        layout: PrintLayout,
        style: DateRenderStyle
    ) -> DateLineMetrics {
        var fontSize = layout.dateFontSize
        var line = makeLine(text: text, style: style, size: fontSize)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        var lineWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))

        var padX: CGFloat = (style == .frostedPill) ? fontSize * 0.65 : layout.dateOutlineWidth / 2
        let availableWidth = max(1, layout.dateRect.width - 2 * padX)
        if lineWidth > availableWidth {
            fontSize *= max(0.55, availableWidth / lineWidth)
            padX = (style == .frostedPill) ? fontSize * 0.65 : layout.dateOutlineWidth / 2
            line = makeLine(text: text, style: style, size: fontSize)
            lineWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        }
        let xOrigin = alignedX(lineWidth: lineWidth, in: layout.dateRect, alignment: layout.dateAlignment, inset: padX)
        let baselineY = verticalBaseline(ascent: ascent, descent: descent, layout: layout, style: style)
        return DateLineMetrics(
            line: line,
            position: CGPoint(x: xOrigin, y: baselineY),
            lineWidth: lineWidth,
            ascent: ascent,
            descent: descent,
            fontSize: fontSize
        )
    }

    private static func makeLine(text: String, style: DateRenderStyle, size: CGFloat) -> CTLine {
        let font = dateFont(for: style, size: size)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true
        ]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    }

    private static func dateFont(for style: DateRenderStyle, size: CGFloat) -> UIFont {
        switch style {
        case .whiteShadow, .whiteDarkOutline:
            return UIFont.systemFont(ofSize: size, weight: .medium)
        case .vintageAmber:
            return UIFont.monospacedSystemFont(ofSize: size * 0.92, weight: .semibold)
        case .editorialSerif:
            let base = UIFont.systemFont(ofSize: size * 1.04, weight: .medium)
            if let serif = base.fontDescriptor.withDesign(.serif),
               let italic = serif.withSymbolicTraits(.traitItalic) {
                return UIFont(descriptor: italic, size: size * 1.04)
            }
            return UIFont(name: "Georgia-Italic", size: size * 1.04) ?? base
        case .frostedPill:
            return UIFont.systemFont(ofSize: size * 0.90, weight: .medium)
        case .whiteStrip:
            return UIFont.systemFont(ofSize: size * 0.88, weight: .medium)
        }
    }

    private static func alignedX(
        lineWidth: CGFloat,
        in rect: CGRect,
        alignment: DateHorizontalAlignment,
        inset: CGFloat
    ) -> CGFloat {
        switch alignment {
        case .leading: return rect.minX + inset
        case .center: return rect.midX - lineWidth / 2
        case .trailing: return rect.maxX - lineWidth - inset
        }
    }

    private static func verticalBaseline(
        ascent: CGFloat,
        descent: CGFloat,
        layout: PrintLayout,
        style: DateRenderStyle
    ) -> CGFloat {
        switch style {
        case .whiteStrip, .frostedPill:
            return layout.dateRect.midY + (ascent - descent) / 2
        default:
            return layout.dateRect.maxY - descent - layout.dateOutlineWidth / 2
        }
    }

    private static func drawShadowedText(
        _ metrics: DateLineMetrics,
        color: UIColor,
        shadowColor: UIColor,
        context: CGContext
    ) {
        // Wide soft shadow pass for legibility on light backgrounds.
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: metrics.fontSize * 0.06),
                          blur: metrics.fontSize * 0.42,
                          color: shadowColor.withAlphaComponent(0.45).cgColor)
        drawFilledLine(metrics.line, at: metrics.position, color: color, context: context)
        context.restoreGState()

        // Tighter crisp shadow + solid fill on top.
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: metrics.fontSize * 0.05),
                          blur: metrics.fontSize * 0.14,
                          color: shadowColor.cgColor)
        drawFilledLine(metrics.line, at: metrics.position, color: color, context: context)
        context.restoreGState()
    }

    private static func drawOutlinedText(
        _ metrics: DateLineMetrics,
        fill: UIColor,
        stroke: UIColor,
        strokeWidth: CGFloat,
        context: CGContext
    ) {
        context.saveGState()
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = metrics.position
        context.setTextDrawingMode(.stroke)
        context.setLineJoin(.round)
        context.setLineCap(.round)
        context.setLineWidth(strokeWidth)
        context.setStrokeColor(stroke.cgColor)
        CTLineDraw(metrics.line, context)
        context.restoreGState()

        drawFilledLine(metrics.line, at: metrics.position, color: fill, context: context)
    }

    private static func drawFrostedPill(_ metrics: DateLineMetrics, context: CGContext) {
        let padX = metrics.fontSize * 0.65
        let padY = metrics.fontSize * 0.28
        let pillRect = CGRect(
            x: metrics.position.x - padX,
            y: metrics.position.y - metrics.ascent - padY,
            width: metrics.lineWidth + 2 * padX,
            height: metrics.ascent + metrics.descent + 2 * padY
        )
        let path = CGPath(roundedRect: pillRect, cornerWidth: pillRect.height / 2,
                          cornerHeight: pillRect.height / 2, transform: nil)
        context.saveGState()
        context.addPath(path)
        context.setFillColor(UIColor(white: 0.07, alpha: 0.50).cgColor)
        context.fillPath()
        context.addPath(path)
        context.setStrokeColor(UIColor.white.withAlphaComponent(0.24).cgColor)
        context.setLineWidth(max(0.5, metrics.fontSize * 0.045))
        context.strokePath()
        context.restoreGState()

        drawFilledLine(metrics.line, at: metrics.position, color: .white, context: context)
    }

    private static func drawFilledLine(_ line: CTLine, at position: CGPoint, color: UIColor, context: CGContext) {
        context.saveGState()
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = position
        context.setTextDrawingMode(.fill)
        context.setFillColor(color.cgColor)
        CTLineDraw(line, context)
        context.restoreGState()
    }
}
