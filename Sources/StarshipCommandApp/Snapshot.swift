import AppKit
import BBCIconMask
import ImageIO
import StarshipCommandCore
import UniformTypeIdentifiers

/// Renders scripted moments of Starship Command to 2048x1664 (@2x) PNGs (`--snapshot <dir>`)
/// and generates the 1024x1024 app icon (`--icon <file.png>`).
enum Snapshot {
    static func render(_ session: Session, _ screen: Screen, scale: CGFloat = 2) -> CGImage? {
        let w = Int(1024 * scale), h = Int(832 * scale)
        guard let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: scale, y: -scale)
        screen.draw(session, in: ctx, size: CGSize(width: 1024, height: 832))
        return ctx.makeImage()
    }

    static func write(_ img: CGImage, _ url: URL) {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, img, nil)
        CGImageDestinationFinalize(dest)
        print("wrote \(url.path)")
    }

    private static func makeSession() -> Session {
        let s = Session(recordsURL: nil, persistDefaults: false)
        s.records = StarFleetRecords(entries: [
            RecordEntry(name: "TOBYLOBSTER", score: 1240),
            RecordEntry(name: "HEXWAB", score: 980),
            RecordEntry(name: "PETER IRVIN", score: 760),
            RecordEntry(name: "ADRIAN N", score: 520),
            RecordEntry(name: "GRAHAM N", score: 410),
            RecordEntry(name: "0XC0DE", score: 310)
        ])
        s.sim.rng = Rng6502(rnd1: 0xCA, rnd2: 0x42)
        return s
    }

    private static func setupCombatScene(_ s: Session, shieldsOn: Bool = false) {
        _ = s.continueKey() // -> combatPrep
        _ = s.continueKey() // -> playing
        s.sim.shieldsActive = shieldsOn
        s.sim.automaticShields = false
        s.sim.totalScore = 184
        s.sim.energy = 2450
        s.sim.velHigh = 3
        s.sim.velLow = 128

        // Place visible enemies & torpedoes cleanly in the playfield
        s.sim.enemies[0].xScr = 0x7F; s.sim.enemies[0].yScr = 0x7F; s.sim.enemies[0].onScreen = true
        s.sim.enemies[0].xPix = 76; s.sim.enemies[0].yPix = 84; s.sim.enemies[0].angle = 12 << 3; s.sim.enemies[0].type = 0

        s.sim.enemies[1].xScr = 0x7F; s.sim.enemies[1].yScr = 0x7F; s.sim.enemies[1].onScreen = true
        s.sim.enemies[1].xPix = 186; s.sim.enemies[1].yPix = 92; s.sim.enemies[1].angle = 20 << 3; s.sim.enemies[1].type = 1

        s.sim.enemies[2].xScr = 0x7E; s.sim.enemies[2].yScr = 0x7E; s.sim.enemies[2].onScreen = false
        s.sim.enemies[2].xPix = 120; s.sim.enemies[2].yPix = 140
        s.sim.enemies[3].xScr = 0x80; s.sim.enemies[3].yScr = 0x81; s.sim.enemies[3].onScreen = false
        s.sim.enemies[4].xScr = 0x7B; s.sim.enemies[4].yScr = 0x7D; s.sim.enemies[4].onScreen = false

        s.sim.starshipTorpedoes[0] = StarshipTorpedo(
            ttl: 12, headXFrac: 0, headXPix: 127, headYFrac: 0, headYPix: 88,
            tailXFrac: 0, tailXPix: 127, tailYFrac: 0, tailYPix: 96
        )
        s.sim.starshipTorpedoes[1] = StarshipTorpedo(
            ttl: 10, headXFrac: 0, headXPix: 127, headYFrac: 0, headYPix: 56,
            tailXFrac: 0, tailXPix: 127, tailYFrac: 0, tailYPix: 64
        )
        s.sim.enemyTorpedoes[0] = EnemyTorpedo(ttl: 18, xFrac: 0, xPix: 100, yFrac: 0, yPix: 106, angle: 12 << 3)
        s.sim.enemyTorpedoes[1] = EnemyTorpedo(ttl: 18, xFrac: 0, xPix: 160, yFrac: 0, yPix: 112, angle: 20 << 3)
    }

    static func run(outputDirectory: String) {
        let dir = URL(fileURLWithPath: outputDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let screen = Screen()
        func shoot(_ s: Session, _ name: String) {
            if let img = render(s, screen) { write(img, dir.appendingPathComponent(name + ".png")) }
        }

        // 00 & 01: Frontiers Title (BBC & Hi-Res)
        var s = makeSession()
        for _ in 0..<20 { s.step(GameControls(), dt: 1.0 / 50.0) }
        s.hiresMode = false
        shoot(s, "00_bbc_title")
        s.hiresMode = true
        shoot(s, "01_hires_title")

        // 02: Combat Preparation (BBC)
        s = makeSession()
        _ = s.continueKey()
        s.hiresMode = false
        shoot(s, "02_bbc_prep")

        // 03..06: Active Combat (BBC, Hi-Res, Green, Amber)
        s = makeSession()
        setupCombatScene(s, shieldsOn: false)
        s.hiresMode = false
        shoot(s, "03_bbc_combat")
        s.hiresMode = true
        shoot(s, "04_hires_combat")
        s.hiresMode = false
        s.phosphor = .green
        shoot(s, "05_bbc_green")
        s.phosphor = .amber
        shoot(s, "06_bbc_amber")

        // 07: Hi-Res Explosion + Shields Active + Escape Capsule
        s = makeSession()
        setupCombatScene(s, shieldsOn: true)
        s.hiresMode = true
        s.sim.enemies[0].energy = 0
        s.sim.enemies[0].flagsOrExplosionTimer = 31
        s.sim.enemies[0].explosionSlot = 1
        s.sim.enemyExplosions[0] = (0..<32).map { i in
            EnemyExplosionPiece(age: UInt8((i * 17) & 0xFF), radiusAndRate: UInt8(0x70 + (i % 16)))
        }
        s.sim.escapeCapsuleLaunched = true
        s.sim.escapeCapsuleOnScreen = true
        s.sim.escapeCapsuleXPix = 96
        s.sim.escapeCapsuleYPix = 148
        shoot(s, "07_hires_explosion")

        // 08: BBC Scanner Failure Static + Low Energy Warning
        s = makeSession()
        setupCombatScene(s, shieldsOn: false)
        s.hiresMode = false
        s.sim.scannerFailureDuration = 40
        s.sim.energy = 380
        let c = GameControls()
        s.step(c, dt: Session.authenticPeriod)
        shoot(s, "08_bbc_static")

        // 09 & 10: Debriefing & 2022 Awards (Hi-Res & BBC)
        s = makeSession()
        s.latestDebrief = AwardsEvaluator.buildDebrief(
            commandNumber: 4,
            starshipType: 3,
            escapeCapsuleLaunched: true,
            escapeCapsuleDestroyed: false,
            totalScore: 542,
            previousTotalScore: 510,
            bonusByte: 0x00
        )
        s.screen = .debriefing
        s.hiresMode = true
        shoot(s, "09_hires_debrief")
        s.hiresMode = false
        shoot(s, "10_bbc_debrief")

        // 11 & 12: Star-Fleet Records & Controls (Hi-Res)
        s = makeSession()
        s.hiresMode = true
        s.openOverlay(.records)
        shoot(s, "11_hires_records")
        s.openOverlay(.controls)
        shoot(s, "12_hires_controls")
    }
}

/// Draws the `1024×1024` macOS App Icon (`StarshipCommandApp --icon <file.png>`):
/// Deep-space nebula, translucent cyan tactical scanner rings, twin plasma torpedoes,
/// and a sleek Hi-Res 3D-shaded twin-nacelle Acornsoft flagship (no red bottom bar).
enum IconRenderer {
    private static func col(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
    }

    private static func radial(_ ctx: CGContext, _ cs: CGColorSpace, _ colors: [CGColor], _ locs: [CGFloat], _ c: CGPoint, _ r: CGFloat) {
        if let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locs) {
            ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: r, options: [])
        }
    }

    private static func poly(_ ctx: CGContext, _ pts: [CGPoint], fill: CGColor? = nil, stroke: CGColor? = nil, lineWidth: CGFloat = 0) {
        guard let first = pts.first else { return }
        ctx.beginPath()
        ctx.move(to: first)
        for p in pts.dropFirst() { ctx.addLine(to: p) }
        ctx.closePath()
        if let fill {
            ctx.setFillColor(fill)
            if let stroke, lineWidth > 0 {
                ctx.setStrokeColor(stroke)
                ctx.setLineWidth(lineWidth)
                ctx.setLineJoin(.round)
                ctx.drawPath(using: .fillStroke)
            } else {
                ctx.fillPath()
            }
        } else if let stroke, lineWidth > 0 {
            ctx.setStrokeColor(stroke)
            ctx.setLineWidth(lineWidth)
            ctx.setLineJoin(.round)
            ctx.strokePath()
        }
    }

    static func write(to path: String) {
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        BBCIconMask.render(to: URL(fileURLWithPath: path), backgroundColor: col(6, 10, 24)) { ctx, rect in
            let c = CGPoint(x: rect.midX, y: rect.midY)

            // 1. Rich deep-space nebula background
            if let bg = CGGradient(
                colorsSpace: cs,
                colors: [col(16, 30, 68), col(8, 14, 34), col(4, 7, 18)] as CFArray,
                locations: [0.0, 0.55, 1.0]
            ) {
                ctx.drawLinearGradient(bg, start: CGPoint(x: rect.minX, y: rect.maxY), end: CGPoint(x: rect.maxX, y: rect.minY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            radial(ctx, cs, [col(38, 118, 224, 0.42), col(22, 58, 148, 0.14), col(8, 18, 52, 0.0)], [0.0, 0.5, 1.0],
                   CGPoint(x: rect.minX + 240, y: rect.maxY - 220), 460)
            radial(ctx, cs, [col(98, 52, 188, 0.32), col(48, 22, 108, 0.10), col(14, 8, 36, 0.0)], [0.0, 0.55, 1.0],
                   CGPoint(x: rect.maxX - 180, y: rect.minY + 230), 420)

            // Crisp deterministic starfield
            var rng: UInt64 = 0x1983_57A2_5419_0007
            func nextUnit() -> CGFloat {
                rng ^= rng >> 12; rng ^= rng << 25; rng ^= rng >> 27
                let v = (rng &* 0x2545F4914F6CDD1D) >> 40
                return CGFloat(v) / CGFloat(1 << 24)
            }
            for i in 0..<140 {
                let x = rect.minX + nextUnit() * rect.width
                let y = rect.minY + nextUnit() * rect.height
                let r: CGFloat = i < 12 ? (1.8 + nextUnit() * 1.4) : (0.7 + nextUnit() * 1.1)
                let starCol = nextUnit() > 0.6 ? col(175, 228, 255, 0.90) : col(245, 248, 255, 0.80)
                if i < 12 {
                    radial(ctx, cs, [starCol, col(120, 210, 255, 0.0)], [0.0, 1.0], CGPoint(x: x, y: y), r * 4.2)
                }
                ctx.setFillColor(starCol)
                ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            }

            // 2. Translucent holographic cyan tactical scanner rings
            radial(ctx, cs, [col(38, 168, 255, 0.24), col(18, 72, 148, 0.10), col(8, 24, 62, 0.0)], [0.0, 0.68, 1.0], c, 325)
            // Soft outer ring glow
            ctx.setStrokeColor(col(65, 200, 255, 0.24))
            ctx.setLineWidth(18)
            ctx.strokeEllipse(in: CGRect(x: c.x - 292, y: c.y - 292, width: 584, height: 584))
            ctx.setStrokeColor(col(98, 224, 255, 0.82))
            ctx.setLineWidth(6)
            ctx.strokeEllipse(in: CGRect(x: c.x - 292, y: c.y - 292, width: 584, height: 584))

            // Subtle inner range ring
            ctx.setStrokeColor(col(80, 210, 255, 0.34))
            ctx.setLineWidth(3.5)
            ctx.strokeEllipse(in: CGRect(x: c.x - 204, y: c.y - 204, width: 408, height: 408))

            // Crosshairs & degree ticks
            ctx.setStrokeColor(col(90, 218, 255, 0.26))
            ctx.setLineWidth(2.5)
            ctx.move(to: CGPoint(x: c.x - 292, y: c.y)); ctx.addLine(to: CGPoint(x: c.x + 292, y: c.y))
            ctx.move(to: CGPoint(x: c.x, y: c.y - 292)); ctx.addLine(to: CGPoint(x: c.x, y: c.y + 292))
            ctx.strokePath()
            ctx.setStrokeColor(col(125, 232, 255, 0.58))
            ctx.setLineWidth(3)
            for k in 0..<24 {
                let ang = CGFloat(k) * .pi / 12.0
                let inner: CGFloat = (k % 6 == 0) ? 268 : 279
                ctx.move(to: CGPoint(x: c.x + cos(ang) * inner, y: c.y + sin(ang) * inner))
                ctx.addLine(to: CGPoint(x: c.x + cos(ang) * 292, y: c.y + sin(ang) * 292))
            }
            ctx.strokePath()

            // 3. Twin luminous cyan plasma torpedo bolts streaking upward ahead of wings
            for side in [-1.0 as CGFloat, 1.0] {
                let bx = c.x + side * 144
                let by0 = c.y + 112
                let by1 = c.y + 266
                radial(ctx, cs, [col(160, 248, 255, 0.85), col(50, 195, 255, 0.30), col(20, 120, 255, 0.0)], [0.0, 0.45, 1.0],
                       CGPoint(x: bx, y: by1 - 24), 68)
                ctx.setLineCap(.round)
                ctx.setStrokeColor(col(70, 215, 255, 0.65))
                ctx.setLineWidth(20)
                ctx.move(to: CGPoint(x: bx, y: by0)); ctx.addLine(to: CGPoint(x: bx, y: by1)); ctx.strokePath()
                ctx.setStrokeColor(col(236, 254, 255))
                ctx.setLineWidth(8)
                ctx.move(to: CGPoint(x: bx, y: by0 + 18)); ctx.addLine(to: CGPoint(x: bx, y: by1)); ctx.strokePath()
            }

            // 4. Hi-Res 3D-Shaded Twin-Nacelle Acornsoft Flagship (pointing straight up)
            ctx.saveGState()
            ctx.translateBy(x: c.x, y: c.y - 14)

            // Twin aft engine plumes
            for side in [-1.0 as CGFloat, 1.0] {
                let px = side * 144
                radial(ctx, cs, [col(165, 248, 255, 0.90), col(42, 182, 255, 0.45), col(20, 100, 255, 0.0)], [0.0, 0.42, 1.0],
                       CGPoint(x: px, y: -148), 64)
                poly(ctx, [CGPoint(x: px - 22, y: -124), CGPoint(x: px + 22, y: -124), CGPoint(x: px, y: -252)],
                     fill: col(68, 215, 255, 0.72))
                poly(ctx, [CGPoint(x: px - 11, y: -124), CGPoint(x: px + 11, y: -124), CGPoint(x: px, y: -206)],
                     fill: col(236, 254, 255, 0.96))
            }

            // Soft hull drop shadow
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: col(0, 0, 0, 0.72))

            // Swept metallic wing bridge connecting nacelles to central hull
            poly(ctx, [
                CGPoint(x: -146, y: 12), CGPoint(x: -44, y: 56),
                CGPoint(x: 44, y: 56), CGPoint(x: 146, y: 12),
                CGPoint(x: 146, y: -56), CGPoint(x: 44, y: -44),
                CGPoint(x: -44, y: -44), CGPoint(x: -146, y: -56),
            ], fill: col(128, 146, 174), stroke: col(32, 46, 72), lineWidth: 3)

            // Left/Right lit wing facets
            poly(ctx, [CGPoint(x: -146, y: 12), CGPoint(x: -44, y: 56), CGPoint(x: -44, y: -16), CGPoint(x: -146, y: -24)],
                 fill: col(196, 210, 232))
            poly(ctx, [CGPoint(x: 146, y: 12), CGPoint(x: 44, y: 56), CGPoint(x: 44, y: -16), CGPoint(x: 146, y: -24)],
                 fill: col(152, 170, 198))

            // Twin cylindrical side engine nacelles + forward cannon barrels
            for side in [-1.0 as CGFloat, 1.0] {
                let nx = side * 144
                // Forward laser cannon barrel
                ctx.setFillColor(col(170, 188, 214))
                ctx.fill(CGRect(x: nx - 10, y: 92, width: 20, height: 54))
                ctx.setFillColor(col(232, 244, 255))
                ctx.fill(CGRect(x: nx - 4, y: 94, width: 6, height: 52))

                // Nacelle body
                let nr = CGRect(x: nx - 34, y: -130, width: 68, height: 226)
                let np = CGPath(roundedRect: nr, cornerWidth: 22, cornerHeight: 22, transform: nil)
                ctx.saveGState()
                ctx.addPath(np); ctx.clip()
                if let ng = CGGradient(
                    colorsSpace: cs,
                    colors: [col(110, 130, 160), col(236, 244, 255), col(168, 186, 214), col(76, 94, 126)] as CFArray,
                    locations: [0.0, 0.34, 0.68, 1.0]
                ) {
                    ctx.drawLinearGradient(ng, start: CGPoint(x: nr.minX, y: 0), end: CGPoint(x: nr.maxX, y: 0), options: [])
                }
                // Glowing cyan nacelle intake ring near top
                ctx.setFillColor(col(65, 224, 255))
                ctx.fill(CGRect(x: nr.minX, y: nr.maxY - 34, width: nr.width, height: 14))
                // Metallic collar ring
                ctx.setFillColor(col(48, 62, 88))
                ctx.fill(CGRect(x: nr.minX, y: nr.minY + 26, width: nr.width, height: 12))
                ctx.restoreGState()
            }

            // Central sleek delta command fuselage
            let hullL = [CGPoint(x: 0, y: 240), CGPoint(x: -64, y: 54), CGPoint(x: -74, y: -102), CGPoint(x: 0, y: -138)]
            let hullR = [CGPoint(x: 0, y: 240), CGPoint(x:  64, y: 54), CGPoint(x:  74, y: -102), CGPoint(x: 0, y: -138)]
            poly(ctx, hullL, fill: col(234, 242, 255))
            poly(ctx, hullR, fill: col(162, 180, 208))

            // Raised central cockpit spine
            poly(ctx, [CGPoint(x: 0, y: 178), CGPoint(x: -36, y: 42), CGPoint(x: -30, y: -90), CGPoint(x: 0, y: -112)],
                 fill: col(250, 252, 255))
            poly(ctx, [CGPoint(x: 0, y: 178), CGPoint(x:  36, y: 42), CGPoint(x:  30, y: -90), CGPoint(x: 0, y: -112)],
                 fill: col(186, 202, 228))
            ctx.restoreGState()

            // Glowing cyan bridge dome / reactor core
            radial(ctx, cs, [col(130, 248, 255, 0.85), col(42, 198, 255, 0.25), col(20, 120, 255, 0.0)], [0.0, 0.5, 1.0],
                   CGPoint(x: 0, y: 18), 54)
            let coreRect = CGRect(x: -24, y: -16, width: 48, height: 68)
            ctx.saveGState()
            ctx.addPath(CGPath(roundedRect: coreRect, cornerWidth: 24, cornerHeight: 24, transform: nil))
            ctx.clip()
            radial(ctx, cs, [col(240, 254, 255), col(88, 228, 255), col(18, 118, 210)], [0.0, 0.55, 1.0],
                   CGPoint(x: -6, y: 28), 44)
            ctx.restoreGState()
            ctx.setStrokeColor(col(210, 248, 255, 0.85))
            ctx.setLineWidth(3)
            ctx.stroke(CGRect(x: -24, y: -16, width: 48, height: 68))

            // Subtle cobalt hull stripe accents
            poly(ctx, [CGPoint(x: -44, y: -38), CGPoint(x: -14, y: -62), CGPoint(x: -14, y: -102), CGPoint(x: -48, y: -88)],
                 fill: col(46, 138, 232))
            poly(ctx, [CGPoint(x:  44, y: -38), CGPoint(x:  14, y: -62), CGPoint(x:  14, y: -102), CGPoint(x:  48, y: -88)],
                 fill: col(32, 98, 186))

            ctx.restoreGState()
        }
    }
}
