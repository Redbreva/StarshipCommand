import AppKit
import StarshipCommandCore

/// Core Graphics drawing helper in a flipped window-point coordinate space (y down).
struct Painter {
    let ctx: CGContext

    enum Align { case leftTop, centerTop, centerCenter, rightTop }

    static func color(_ r: Int, _ g: Int, _ b: Int, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: a)
    }

    static func hex(_ rgb: UInt32, _ a: CGFloat = 1) -> CGColor {
        color(Int((rgb >> 16) & 0xFF), Int((rgb >> 8) & 0xFF), Int(rgb & 0xFF), a)
    }

    static func premultiplied(_ r: Int, _ g: Int, _ b: Int, _ a: Int) -> CGColor {
        let k = CGFloat(a) / 255
        return CGColor(srgbRed: CGFloat(r) / 255 / k, green: CGFloat(g) / 255 / k, blue: CGFloat(b) / 255 / k, alpha: k)
    }

    static let white = color(255, 255, 255)
    static let black = color(0, 0, 0)

    func rectFilled(_ r: CGRect, _ c: CGColor, radius: CGFloat = 0) {
        ctx.setFillColor(c)
        if radius > 0 {
            ctx.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil))
            ctx.fillPath()
        } else {
            ctx.fill(r)
        }
    }

    func rectStroke(_ r: CGRect, _ width: CGFloat, _ c: CGColor, radius: CGFloat = 0) {
        let inset = r.insetBy(dx: width / 2, dy: width / 2)
        ctx.setStrokeColor(c)
        ctx.setLineWidth(width)
        if radius > 0 {
            ctx.addPath(CGPath(roundedRect: inset, cornerWidth: max(radius - width / 2, 0), cornerHeight: max(radius - width / 2, 0), transform: nil))
            ctx.strokePath()
        } else {
            ctx.stroke(inset)
        }
    }

    func line(_ a: CGPoint, _ b: CGPoint, _ width: CGFloat, _ c: CGColor, cap: CGLineCap = .butt) {
        ctx.setStrokeColor(c)
        ctx.setLineWidth(width)
        ctx.setLineCap(cap)
        ctx.beginPath()
        ctx.move(to: a)
        ctx.addLine(to: b)
        ctx.strokePath()
    }

    func circleFilled(_ c: CGPoint, _ r: CGFloat, _ col: CGColor) {
        ctx.setFillColor(col)
        ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    }

    func circleStroke(_ c: CGPoint, _ r: CGFloat, _ width: CGFloat, _ col: CGColor) {
        ctx.setStrokeColor(col)
        ctx.setLineWidth(width)
        ctx.strokeEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    }

    private static var fontCache: [Int: NSFont] = [:]
    private static var regularCache: [Int: NSFont] = [:]

    static func mono(_ size: CGFloat) -> NSFont {
        let key = Int((size * 8).rounded())
        if let f = fontCache[key] { return f }
        let f = NSFont(name: "Menlo-Bold", size: size) ?? NSFont.monospacedSystemFont(ofSize: size, weight: .bold)
        fontCache[key] = f
        return f
    }

    static func monoRegular(_ size: CGFloat) -> NSFont {
        let key = Int((size * 8).rounded())
        if let f = regularCache[key] { return f }
        let f = NSFont(name: "Menlo-Regular", size: size) ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        regularCache[key] = f
        return f
    }

    @discardableResult
    func text(_ p: CGPoint, _ align: Align, _ s: String, _ size: CGFloat, _ c: CGColor, regular: Bool = false) -> CGRect {
        guard size > 0.5, !s.isEmpty else { return CGRect(origin: p, size: .zero) }
        let font = regular ? Painter.monoRegular(size) : Painter.mono(size)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor(cgColor: c) ?? .white]
        let str = NSAttributedString(string: s, attributes: attrs)
        let sz = str.size()
        let origin: CGPoint
        switch align {
        case .leftTop: origin = p
        case .centerTop: origin = CGPoint(x: p.x - sz.width / 2, y: p.y)
        case .centerCenter: origin = CGPoint(x: p.x - sz.width / 2, y: p.y - sz.height / 2)
        case .rightTop: origin = CGPoint(x: p.x - sz.width, y: p.y)
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        str.draw(at: origin)
        NSGraphicsContext.restoreGraphicsState()
        return CGRect(origin: origin, size: sz)
    }

    func wrappedText(_ s: String, in rect: CGRect, size: CGFloat, lineHeight: CGFloat, color c: CGColor, align: Align = .leftTop) -> CGFloat {
        let words = s.split(separator: " ").map(String.init)
        let font = Painter.mono(size)
        var line = ""
        var y = rect.minY
        func flush(_ text: String) {
            let x: CGFloat = align == .centerTop ? rect.midX : rect.minX
            self.text(CGPoint(x: x, y: y), align, text, size, c)
            y += lineHeight
        }
        for w in words {
            let candidate = line.isEmpty ? w : "\(line) \(w)"
            let wPx = (candidate as NSString).size(withAttributes: [.font: font]).width
            if wPx <= rect.width || line.isEmpty {
                line = candidate
            } else {
                flush(line)
                line = w
            }
        }
        if !line.isEmpty { flush(line) }
        return y
    }

    /// A smooth picture centred on a point, turned clockwise
    func picture(_ img: CGImage, at c: CGPoint, width: CGFloat, turned: CGFloat = 0) {
        ctx.saveGState()
        ctx.interpolationQuality = .high
        ctx.translateBy(x: c.x, y: c.y)
        if turned != 0 { ctx.rotate(by: turned) }
        ctx.scaleBy(x: 1, y: -1)
        let h = width * CGFloat(img.height) / CGFloat(img.width)
        ctx.draw(img, in: CGRect(x: -width / 2, y: -h / 2, width: width, height: h))
        ctx.restoreGState()
    }

    /// A soft spot of light
    func glow(_ c: CGPoint, _ r: CGFloat, _ stops: [(CGFloat, CGColor)], stretch: CGFloat = 1) {
        guard r > 0, let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: stops.map { $0.1 } as CFArray, locations: stops.map { $0.0 }) else { return }
        ctx.saveGState()
        ctx.translateBy(x: c.x, y: c.y)
        ctx.scaleBy(x: 1, y: stretch)
        ctx.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: r, options: [])
        ctx.restoreGState()
    }

    func image(_ img: CGImage, in r: CGRect, smooth: Bool = false) {
        ctx.saveGState()
        ctx.interpolationQuality = smooth ? .high : .none
        ctx.translateBy(x: r.minX, y: r.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(img, in: CGRect(origin: .zero, size: r.size))
        ctx.restoreGState()
    }
}
