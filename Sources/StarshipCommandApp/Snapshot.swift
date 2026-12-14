import AppKit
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

/// Draws the 1024x1024 macOS app icon (`StarshipCommandApp --icon <file.png>`).
enum IconRenderer {
    static func write(to path: String) {
        let n = 1024
        guard let ctx = CGContext(
            data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return }
        let size = CGFloat(n)
        ctx.translateBy(x: 0, y: size)
        ctx.scaleBy(x: 1, y: -1)
        let p = Painter(ctx: ctx)

        // Rounded square deep-space chassis
        let inset: CGFloat = 100
        let bg = CGRect(x: inset, y: inset, width: size - 2 * inset, height: size - 2 * inset)
        p.rectFilled(bg, Painter.color(10, 14, 26), radius: 185)
        p.rectStroke(bg, 10, Painter.color(55, 95, 160, 0.7), radius: 185)

        // Tactical radar rings
        let c = CGPoint(x: size / 2, y: size / 2 - 20)
        p.circleFilled(c, 285, Painter.color(16, 30, 56, 0.7))
        p.circleStroke(c, 285, 12, Painter.color(65, 185, 255, 0.75))
        p.circleStroke(c, 195, 5, Painter.color(65, 185, 255, 0.35))

        // Twin torpedo bolts
        p.line(CGPoint(x: c.x - 160, y: c.y - 120), CGPoint(x: c.x - 160, y: c.y - 230), 18, Painter.color(110, 235, 255), cap: .round)
        p.line(CGPoint(x: c.x + 160, y: c.y - 120), CGPoint(x: c.x + 160, y: c.y - 230), 18, Painter.color(110, 235, 255), cap: .round)

        // Flagship 16x16 bitmap scaled cleanly in center
        let ship = ShipData.ship(forType: 0)
        let px: CGFloat = 24
        let tl = CGPoint(x: c.x - 8 * px, y: c.y - 8 * px)
        for r in 0..<16 {
            for col in 0..<16 where ship.bitmap[r][col] {
                let rect = CGRect(x: tl.x + CGFloat(col) * px, y: tl.y + CGFloat(r) * px, width: px + 1, height: px + 1)
                let isCore = (col >= 6 && col <= 9 && r >= 4 && r <= 11)
                p.rectFilled(rect, isCore ? Painter.hex(ship.accentHex) : Painter.color(235, 242, 255))
            }
        }

        // Signature BBC red function-key accent bar
        p.rectFilled(CGRect(x: bg.minX + 120, y: bg.maxY - 96, width: bg.width - 240, height: 26), Painter.color(215, 65, 55), radius: 10)

        guard let img = ctx.makeImage() else { return }
        Snapshot.write(img, URL(fileURLWithPath: path))
    }
}
