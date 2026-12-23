import AppKit
import StarshipCommandCore

/// The Hi-Res pictures, rendered in Blender (tools/ship_art): the eleven starships, the six
/// attackers at 64 angles, and the title's planet, laid out flat for `Planet` to turn.
enum Art {
    /// The app's resources: beside the program when it is run from the build folder, else in the app
    private static let folder: URL = {
        let name = "StarshipCommand_StarshipCommandApp.bundle"
        let places = [Bundle.main.resourceURL, Bundle.main.executableURL?.resolvingSymlinksInPath().deletingLastPathComponent()]
        // How deep the pictures sit in it depends on the version of the build tools
        for p in places.compactMap({ $0?.appendingPathComponent(name) }) {
            for inner in ["Contents/Resources/Resources", "Contents/Resources", "Resources", ""] {
                let f = inner.isEmpty ? p : p.appendingPathComponent(inner)
                if FileManager.default.fileExists(atPath: f.appendingPathComponent("ship_0.png").path) { return f }
            }
        }
        fatalError("\(name) is missing")
    }()

    static func load(_ file: String) -> CGImage {
        let url = folder.appendingPathComponent(file)
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
        else { fatalError("\(file) is missing") }
        return img
    }

    static let ships = (0..<11).map { load("ship_\($0).png") }
    /// The first starship in the light of the title's planet
    static let titleShip = load("ship_title.png")

    static let turns = 64
    private static let cell = 184
    static let attackers: [[CGImage]] = (0..<6).map { n in
        let sheet = load("attacker_\(n).png")
        return (0..<turns).map { sheet.cropping(to: CGRect(x: $0 % 8 * cell, y: $0 / 8 * cell, width: cell, height: cell))! }
    }

    /// The pictures' widths, in pixels of the BBC sprite
    static let shipSpan: CGFloat = 18, attackerSpan: CGFloat = 23

    /// Each starship's engines: x from its middle, y ahead of it, and the size of the bell, in the same pixels
    static let engines: [[(x: CGFloat, y: CGFloat, r: CGFloat)]] = [
        [(0, -7.9, 1.2)],
        [(0, -7.0, 0.95), (-6, -7.0, 1), (6, -7.0, 1)],
        [(-1.1, -7.7, 0.5), (1.1, -7.7, 0.5), (-3.3, -7.7, 0.5), (3.3, -7.7, 0.5), (-7, -6.3, 0.5), (7, -6.3, 0.5)],
        [(0, -7.8, 0.5), (-6, -5.6, 0.85), (6, -5.6, 0.85), (-1.9, -6.5, 0.45), (1.9, -6.5, 0.45)],
        [(-1.3, -7.7, 0.8), (1.3, -7.7, 0.8)],
        [(-6.5, -7.1, 0.65), (6.5, -7.1, 0.65), (-1.15, -7.5, 0.7), (1.15, -7.5, 0.7)],
        [(-1.5, -6.7, 0.65), (1.5, -6.7, 0.65), (0, -6.9, 0.5)],
        [(-6, -6.8, 1), (6, -6.8, 1), (-1.35, -6.6, 0.55), (1.35, -6.6, 0.55)],
        [(-1.1, -6.2, 0.5), (1.1, -6.2, 0.5), (-4.3, -5.9, 0.4), (4.3, -5.9, 0.4), (-5.3, -5.8, 0.35), (5.3, -5.8, 0.35)],
        [(-6, -7.1, 0.9), (6, -7.1, 0.9), (-1.05, -7.6, 0.75), (1.05, -7.6, 0.75)],
        [(0, -7.3, 0.8)]
    ]

    /// Reads everything in, so that the first battle doesn't have to wait for it
    static func warm() { _ = ships; _ = titleShip; _ = attackers; Planet.shared.warm() }
}

/// The title's planet: a globe turned under a sun that stays where it is.
final class Planet: @unchecked Sendable {
    static let shared = Planet()

    /// Where the light comes from (right, up, towards us), as in tools/ship_art/globe.py: above, a little left and
    /// just behind, so that the text at the foot is over the night side
    static let sun = normal((-0.34, 0.88, -0.26))
    /// The air's depth, as a share of the globe's radius
    static let air = 0.07

    private static func normal(_ v: (Double, Double, Double)) -> (Double, Double, Double) {
        let l = (v.0 * v.0 + v.1 * v.1 + v.2 * v.2).squareRoot()
        return (v.0 / l, v.1 / l, v.2 / l)
    }

    /// What doesn't change at one dot of the picture as the globe turns
    private struct Dot {
        var u: Float = 0, row: Int32 = -1          // where on the maps, before turning; -1: not on the globe
        var day: Float = 0, night: Float = 0       // how lit it is, and how far its towns' lights show
        var haze: Float = 0, shine: Float = 0      // the air in front of it, and the sun on its sea
        var edge: Float = 0                        // of the globe over the sky
    }

    private let w: Int, h: Int
    private let land: [UInt8], masks: [UInt8]
    private var dots: [Dot] = []
    private var size = (0, 0)
    private var last: (key: Int, image: CGImage)?

    private init() {
        func bytes(_ img: CGImage) -> [UInt8] {
            var b = [UInt8](repeating: 0, count: img.width * img.height * 4)
            let c = CGContext(data: &b, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4,
                              space: img.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            c.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
            return b
        }
        let l = Art.load("planet_land.jpg"), m = Art.load("planet_masks.png")
        w = l.width; h = l.height; land = bytes(l); masks = bytes(m)
    }

    func warm() {}

    /// The globe's axis is tipped as it is in Blender: turned about x, then y, then z
    private static func onGlobe(_ p: (Double, Double, Double)) -> (Double, Double, Double) {
        let (a, b, c) = (-78 * Double.pi / 180, 20 * Double.pi / 180, 35 * Double.pi / 180)
        // The turns undone, last first
        var (x, y, z) = p
        (x, y) = (x * cos(c) + y * sin(c), -x * sin(c) + y * cos(c))
        (x, z) = (x * cos(b) - z * sin(b), x * sin(b) + z * cos(b))
        (y, z) = (y * cos(a) + z * sin(a), -y * sin(a) + z * cos(a))
        return (x, y, z)
    }

    private func layOut(_ side: Int, _ rows: Int) {
        size = (side, rows)
        dots = [Dot](repeating: Dot(), count: side * rows)
        let r = Double(side) / 2 / (1 + Planet.air), c = Double(side) / 2, s = Planet.sun
        func step(_ v: Double, _ a: Double, _ b: Double) -> Double { let t = min(max((v - a) / (b - a), 0), 1); return t * t * (3 - 2 * t) }
        for j in 0..<rows {
            for i in 0..<side {
                let x = (Double(i) + 0.5 - c) / r, y = (c - Double(j) - 0.5) / r, d = (x * x + y * y).squareRoot()
                guard d < 1 + Planet.air else { continue }
                var q = Dot()
                let k = min(d, 0.9995), nx = x / max(d, 1e-9) * k, ny = y / max(d, 1e-9) * k, nz = (1 - k * k).squareRoot()
                let lit = nx * s.0 + ny * s.1 + nz * s.2
                q.edge = Float(min(max((1 - d) * r + 0.5, 0), 1))
                q.day = Float(pow(step(lit, -0.10, 0.62), 0.72))
                q.night = Float(1 - step(lit, -0.12, 0.08))
                let glow = step(lit, -0.30, 0.55)
                // The air is deepest where the globe curves away, and thins out above it
                q.haze = Float(d < 1 ? (0.10 + 0.75 * pow(1 - nz, 2.6)) * glow : pow(1 - (d - 1) / Planet.air, 2.4) * 0.85 * glow)
                let t = 2 * lit * nz - s.2
                q.shine = Float(pow(max(t, 0), 14) * 0.45)
                if d < 1 + 1 / r {
                    let g = Planet.onGlobe((nx, ny, nz))
                    q.u = Float(atan2(g.1, g.0) / (2 * .pi) + 0.5) * Float(w)
                    q.row = Int32(min(max(Int((0.5 - asin(min(max(g.2, -1), 1)) / .pi) * Double(h)), 0), h - 1))
                }
                dots[j * side + i] = q
            }
        }
    }

    /// The top `share` of the globe with its air, `side` dots across, turned by `turn` (0 to 1)
    func picture(side: Int, share: Double, turn: Double) -> CGImage {
        let rows = max(Int(Double(side) * share), 1)
        let shift = (turn - turn.rounded(.down)) * Double(w)
        let key = Int(shift * 4) &* 31 &+ side &* 1_000_003 &+ rows
        if let last, last.key == key { return last.image }
        if size != (side, rows) { layOut(side, rows) }
        var px = [UInt8](repeating: 0, count: side * rows * 4)
        let (w, mask) = (w, w - 1), move = Float(shift), clouds = Float(shift * 1.25), bands = 16
        precondition(w & mask == 0, "the maps' width is a power of two")
        px.withUnsafeMutableBufferPointer { out in
            dots.withUnsafeBufferPointer { dots in
                land.withUnsafeBufferPointer { land in
                    masks.withUnsafeBufferPointer { masks in
                        nonisolated(unsafe) let (out, dots, land, masks) = (out, dots, land, masks)
                        DispatchQueue.concurrentPerform(iterations: bands) { band in
                            for n in side * (rows * band / bands) ..< side * (rows * (band + 1) / bands) {
                                let q = dots[n]
                                if q.haze == 0 && q.edge == 0 { continue }
                                // The blue of the air
                                var (r, g, b): (Float, Float, Float) = (118, 178, 255)
                                var a = q.haze
                                if q.row >= 0 && q.edge > 0 {
                                    let line = Int(q.row) * w
                                    let u = q.u + move, i = Int(u), f = u - Float(i)
                                    let l0 = (line + (i & mask)) << 2, l1 = (line + ((i + 1) & mask)) << 2
                                    let v = q.u + clouds, ci = Int(v), cf = v - Float(ci)
                                    let c0 = (line + (ci & mask)) << 2, c1 = (line + ((ci + 1) & mask)) << 2, c2 = (line + ((ci + 5) & mask)) << 2
                                    func at(_ m: UnsafeBufferPointer<UInt8>, _ x: Int, _ y: Int, _ t: Float) -> Float { Float(m[x]) + (Float(m[y]) - Float(m[x])) * t }
                                    let cloud = at(masks, c0, c1, cf) / 255, town = at(masks, l0 + 1, l1 + 1, f) / 255, sea = at(masks, l0 + 2, l1 + 2, f) / 255
                                    // Cloud tops, with one side lighter than the other
                                    let top = 236 + min(max((cloud - Float(masks[c2]) / 255) * 90, -46), 19)
                                    let shine = q.shine * sea * (1 - cloud) * 255, lamp = q.night * town * (1 - cloud * 0.75)
                                    func mix(_ k: Int, _ lampCol: Float, _ air: Float) -> Float {
                                        let ground = at(land, l0 + k, l1 + k, f)
                                        let day = (ground + (top - ground) * cloud) * q.day + shine + lamp * lampCol
                                        return day + (air - day) * q.haze
                                    }
                                    let (sr, sg, sb) = (mix(0, 255, r), mix(1, 196, g), mix(2, 120, b))
                                    (r, g, b) = (r * a * (1 - q.edge) + sr * q.edge, g * a * (1 - q.edge) + sg * q.edge, b * a * (1 - q.edge) + sb * q.edge)
                                    a = a * (1 - q.edge) + q.edge
                                } else {
                                    (r, g, b) = (r * a, g * a, b * a)
                                }
                                let o = n << 2, most = a * 255
                                out[o] = UInt8(min(max(r, 0), most)); out[o + 1] = UInt8(min(max(g, 0), most)); out[o + 2] = UInt8(min(max(b, 0), most)); out[o + 3] = UInt8(most)
                            }
                        }
                    }
                }
            }
        }
        let img = CGImage(width: side, height: rows, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: CGDataProvider(data: Data(px) as CFData)!,
                          decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
        last = (key, img)
        return img
    }
}
