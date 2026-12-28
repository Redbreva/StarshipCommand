// Authentic BBC Micro Mode 4 display (320x256, 2-colour monochrome) upscaled to 1024x768
// with CRT scanlines and Classic / Green / Amber phosphor tinting.

import Foundation

public final class BBCRenderer {
    public static let width = 320
    public static let height = 256
    public static let outWidth = 1024
    public static let outHeight = 768

    /// 1-bit framebuffer (false = black, true = white/phosphor)
    public private(set) var buffer = [Bool](repeating: false, count: width * height)
    private var outPixels = [UInt32](repeating: 0, count: outWidth * outHeight)

    public init() {}

    public func clear() {
        for i in 0..<buffer.count { buffer[i] = false }
    }

    @inline(__always)
    public func setPixel(_ x: Int, _ y: Int, _ on: Bool = true) {
        if x < 0 || x >= Self.width || y < 0 || y >= Self.height { return }
        buffer[y * Self.width + x] = on
    }

    @inline(__always)
    public func setPlayPixel(_ x: Int, _ y: Int) {
        let wx = x & 0xFF
        let wy = y & 0xFF
        buffer[wy * Self.width + wx] = true
    }

    public func drawHLine(x0: Int, x1: Int, y: Int, on: Bool = true) {
        if y < 0 || y >= Self.height { return }
        let a = max(0, min(x0, x1)), b = min(Self.width - 1, max(x0, x1))
        if a > b { return }
        let row = y * Self.width
        for x in a...b { buffer[row + x] = on }
    }

    public func drawVLine(x: Int, y0: Int, y1: Int, on: Bool = true) {
        if x < 0 || x >= Self.width { return }
        let a = max(0, min(y0, y1)), b = min(Self.height - 1, max(y0, y1))
        if a > b { return }
        for y in a...b { buffer[y * Self.width + x] = on }
    }

    public func fillRect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, on: Bool = true) {
        let x0 = max(0, x), y0 = max(0, y)
        let x1 = min(Self.width, x + w), y1 = min(Self.height, y + h)
        if x0 >= x1 || y0 >= y1 { return }
        for py in y0..<y1 {
            let row = py * Self.width
            for px in x0..<x1 { buffer[row + px] = on }
        }
    }

    /// Draws an 8x8 BBC MOS character at character cell `(col, row)` (40x32 grid).
    public func drawChar(_ ch: Character, col: Int, row: Int, inverted: Bool = false) {
        drawCharAtPixel(ch, px: col * 8, py: row * 8, inverted: inverted)
    }

    public func drawCharAtPixel(_ ch: Character, px: Int, py: Int, inverted: Bool = false) {
        let glyph = BBCFont.glyph(ch)
        for gy in 0..<8 {
            let bits = glyph[gy]
            for gx in 0..<8 {
                let isSet = (bits & (0x80 >> gx)) != 0
                let val = inverted ? !isSet : isSet
                setPixel(px + gx, py + gy, val)
            }
        }
    }

    public func drawText(_ text: String, col: Int, row: Int, inverted: Bool = false) {
        var c = col
        for ch in text {
            drawChar(ch, col: c, row: row, inverted: inverted)
            c += 1
        }
    }

    public func drawTextAtPixel(_ text: String, px: Int, py: Int, inverted: Bool = false) {
        var x = px
        for ch in text {
            drawCharAtPixel(ch, px: x, py: py, inverted: inverted)
            x += 8
        }
    }

    public func drawWrappedText(_ text: String, col: Int, startRow: Int, maxCols: Int) -> Int {
        let words = text.split(separator: " ").map(String.init)
        var line = ""
        var row = startRow
        for w in words {
            if line.isEmpty {
                line = w
            } else if line.count + 1 + w.count <= maxCols {
                line += " " + w
            } else {
                drawText(line, col: col, row: row)
                row += 1
                line = w
            }
        }
        if !line.isEmpty {
            drawText(line, col: col, row: row)
            row += 1
        }
        return row
    }

    private func drawRuleRow(_ row: Int) {
        drawText(String(repeating: "_", count: 40), col: 0, row: row)
    }

    private func drawStarship16(_ ship: StarshipDesign, px: Int, py: Int) {
        for r in 0..<16 {
            for c in 0..<16 where ship.bitmap[r][c] {
                setPixel(px + c, py + r, true)
            }
        }
    }

    // MARK: - Render Screens

    public func render(_ session: Session) {
        clear()
        switch session.overlay {
        case .records:
            renderRecords(session)
            return
        case .controls:
            renderControls(session)
            return
        case .none:
            break
        }

        switch session.screen {
        case .frontiersTitle:
            renderFrontiersTitle(session)
        case .combatPrep:
            renderCombatPrep(session)
        case .playing:
            renderCombat(session)
        case .debriefing:
            renderDebriefing(session)
        case .nameEntry:
            renderNameEntry(session)
        }
    }

    /// "Press <RETURN>", and the controller's button when there is one
    private func drawPress(_ session: Session, _ word: String, row: Int) {
        guard let pad = session.padNames else {
            drawText("\(word) <RETURN>", col: word == "press" ? 12 : 13, row: row)
            return
        }
        let text = "\(word) <RETURN> or <\(pad.confirm)>"
        drawText(text, col: (40 - text.count) / 2, row: row)
    }

    private func renderFrontiersTitle(_ session: Session) {
        // Spinning 128-star globe offset by +48 vertically (`eor_frontier_pixel`, line 9683)
        for star in session.frontierStars {
            let sx = Int(star.xPix) + 32 // centered visually across 320 px Mode 4 (256-px globe centered at x=160)
            let sy = Int(star.yPix &+ 48)
            if sx >= 0 && sx < Self.width && sy >= 32 && sy < 246 {
                setPixel(sx, sy, true)
            }
        }
        // The first starship of the fleet, three times its size, clear of the stars behind it. The app adds the lettering.
        let ship = ShipData.ship(forType: 0), size = 3, left = Self.width / 2 - 8 * size, top = 137 - 8 * size
        func isShip(_ r: Int, _ c: Int) -> Bool { (0..<16).contains(r) && (0..<16).contains(c) && ship.bitmap[r][c] }
        for y in -size..<17 * size {
            for x in -size..<17 * size {
                let r = Int((Double(y) / Double(size)).rounded(.down)), c = Int((Double(x) / Double(size)).rounded(.down))
                let near = (-1...1).contains { dy in (-1...1).contains { dx in isShip(r + dy, c + dx) } }
                if near { setPixel(left + x, top + y, isShip(r, c)) }
            }
        }
    }

    private func renderCombatPrep(_ session: Session) {
        drawRuleRow(0)
        drawText("**** COMBAT PREPARATION ****", col: 5, row: 2)
        drawRuleRow(3)

        let story = "The frontiers of space are frequently penetrated by hostile alien ships. These are tackled by battle starships, the command of which is given to deserving captains from the Star-Fleet."
        _ = drawWrappedText(story, col: 3, startRow: 5, maxCols: 35)

        let sim = session.sim
        let rows: [(Int, String, Bool)] = [
            (13, "f0  View starship controls", false),
            (14, "f1  View Star-Fleet records", false),
            (16, "f2  Enable  the sound effects", session.soundEnabled),
            (17, "f3  Disable the sound effects", !session.soundEnabled),
            (19, "f4  Small   starship torpedoes", !sim.starshipLargeTorpedoes),
            (20, "f5  Large   starship torpedoes", sim.starshipLargeTorpedoes),
            (22, "f6  Small   enemy torpedoes", !sim.enemyLargeTorpedoes),
            (23, "f7  Large   enemy torpedoes", sim.enemyLargeTorpedoes),
            (25, "f8  Keyboard", session.controlMode == .keys),
            (26, "f9  Joystick", session.controlMode == .joystick)
        ]
        for (r, text, marked) in rows {
            drawText(text, col: 6, row: r)
            if marked {
                drawChar("*", col: 9, row: r)
            }
        }
        drawPress(session, "Press", row: 31)
    }

    private func renderControls(_ session: Session) {
        drawRuleRow(0)
        drawText("**** CONTROLS ****", col: 10, row: 2)
        drawRuleRow(3)

        let items: [(Int, String)] = [
            (5,  "Z / LEFT   -  Rotate left"),
            (6,  "X / RIGHT  -  Rotate right"),
            (7,  "RET / N / SPACE - Fire torpedoes"),
            (8,  ": / M / UP -  Thrust"),
            (9,  "/ / , / DN -  Brake"),
            (11, "F          -  Launch port capsule"),
            (12, "G          -  Launch stbd capsule"),
            (14, "All above may operate together"),
            (16, "B          -  Shields ON / Scan OFF"),
            (17, "V          -  Scanners ON / Shld OFF"),
            (18, "C          -  Auto-Changeover ON"),
            (20, "1 / 2      -  Rotation Dampers ON/OFF"),
            (21, "3 / 4      -  Velocity Dampers ON/OFF"),
            (23, "F12        -  BBC Mode / Hi-Res"),
            (24, "O          -  Phosphor Classic/Grn/Amb"),
            (26, "P          -  Pause"),
            (27, "SPACE      -  Resume")
        ]
        for (r, line) in items {
            drawText(line, col: 2, row: r)
        }
        drawPress(session, "Press", row: 31)
    }

    private func renderRecords(_ session: Session) {
        drawRuleRow(0)
        drawText("**** STAR-FLEET RECORDS ****", col: 5, row: 2)
        drawRuleRow(3)

        let intro = "Below is a list of the most highly rated of Star-Fleet's past commanders."
        _ = drawWrappedText(intro, col: 4, startRow: 6, maxCols: 33)

        for i in 0..<8 {
            let row = 10 + i * 2
            if i < session.records.entries.count {
                let entry = session.records.entries[i]
                let paddedName = entry.name.padding(toLength: 13, withPad: " ", startingAt: 0)
                let line = String(format: "%d   %@   %6d", i + 1, paddedName, entry.score)
                drawText(line, col: 6, row: row)
            } else {
                drawText("\(i + 1)   -------------   ------", col: 6, row: row)
            }
        }
        drawPress(session, "Press", row: 31)
    }

    private func renderNameEntry(_ session: Session) {
        drawRuleRow(0)
        drawText("**** STAR-FLEET RECORDS ****", col: 5, row: 2)
        drawRuleRow(3)

        drawText("Enter your name for Star-Fleet records.", col: 0, row: 10)
        let cursor = Int(session.renderTime * 3) % 2 == 0 ? "_" : " "
        let shown = (session.enteredName + cursor).prefix(13)
        drawText(String(shown), col: 13, row: 15)
        drawText("-------------", col: 13, row: 16)
        if let pad = session.padNames {
            drawText("Up/Down letter, \(pad.confirm) next", col: 6, row: 20)
            drawText("\(pad.back) rub out, \(pad.start) done", col: 6, row: 21)
        }
        drawText("Press <RETURN>", col: 13, row: 31)
    }

    private func renderDebriefing(_ session: Session) {
        guard let d = session.latestDebrief else { return }
        let ship = ShipData.ship(forType: d.starshipType)
        // 13 starships across row 1 (`plot_starship_heading`, lines 3887–3931)
        for i in 0..<13 {
            drawStarship16(ship, px: 4 + i * 24, py: 8)
        }
        drawRuleRow(0)
        drawRuleRow(3)
        drawText(String(format: "**** STARSHIP COMMAND %02d ****", d.commandNumber), col: 5, row: 5)

        var r = 9
        for line in d.statusLines {
            r = drawWrappedText(line, col: 4, startRow: r, maxCols: 33)
        }
        r += 1
        r = drawWrappedText(d.experienceText, col: 4, startRow: r, maxCols: 33)

        if let auth = d.authoritiesText {
            r += 1
            r = drawWrappedText(auth, col: 4, startRow: r, maxCols: 33)
        }
        if let award = d.awardText {
            r += 1
            _ = drawWrappedText(award, col: 4, startRow: r, maxCols: 33)
        }

        drawRuleRow(29)
        drawPress(session, "Press", row: 31)
    }

    private func renderCombat(_ session: Session) {
        let sim = session.sim

        // 1. Play area frame & console border (`energy_string` VDU 25 lines)
        drawHLine(x0: 0, x1: 319, y: 0)
        drawHLine(x0: 0, x1: 319, y: 255)
        drawVLine(x: 0, y0: 0, y1: 255)
        drawVLine(x: 255, y0: 0, y1: 255)
        drawVLine(x: 319, y0: 0, y1: 255)
        drawHLine(x0: 256, x1: 319, y: 64)
        drawHLine(x0: 256, x1: 319, y: 131)
        drawHLine(x0: 256, x1: 319, y: 212)
        drawHLine(x0: 256, x1: 319, y: 231)

        // 2. Stars
        for star in sim.stars {
            setPlayPixel(Int(star.xPix), Int(star.yPix))
        }

        // 3. Starship at centre (120, 120) if not exploded
        if !sim.starshipHasExploded {
            drawStarship16(ShipData.ship(forType: sim.starshipType), px: 120, py: 120)
        } else {
            drawStarshipExplosion(sim)
        }

        // 4. Enemies & enemy explosions
        for (idx, enemy) in sim.enemies.enumerated() {
            if enemy.isExploding {
                if enemy.onScreen || enemy.prevOnScreen {
                    drawEnemyExplosion(sim: sim, enemy: enemy, idx: idx)
                }
            } else if enemy.onScreen && !enemy.isCloaked {
                let cache = enemy.baseClass == 0 ? sim.enemyCacheA : sim.enemyCacheB
                let angleIdx = Int(enemy.angle >> 3) & 31
                let arcs = cache[angleIdx]
                let cx = Int(enemy.xPix)
                let cy = Int(enemy.yPix)
                for arc in arcs {
                    let pts = EnemyData.traceArcPixels(
                        centerX: cx, centerY: cy,
                        startX: cx + Int(arc.dx), startY: cy + Int(arc.dy),
                        startAngle: arc.startAngle, length: Int(arc.length),
                        angleStep: 1, boundaryCheck: true
                    )
                    for (px, py) in pts {
                        setPlayPixel(px, py)
                    }
                }
            }
        }

        // 5. Starship torpedoes
        for t in sim.starshipTorpedoes where t.active {
            if t.ttl <= 1 {
                drawExpiringTorpedo(x: Int(t.headXPix), y: Int(t.headYPix))
            } else if sim.starshipLargeTorpedoes {
                drawPlot3x4(x: Int(t.headXPix), y: Int(t.headYPix))
            } else {
                let hx = Int(t.headXPix), hy = Int(t.headYPix)
                let tx = Int(t.tailXPix), ty = Int(t.tailYPix)
                let mx = ((Int(t.headXPix) << 8 | Int(t.headXFrac)) + (Int(t.tailXPix) << 8 | Int(t.tailXFrac))) >> 9
                let my = ((Int(t.headYPix) << 8 | Int(t.headYFrac)) + (Int(t.tailYPix) << 8 | Int(t.tailYFrac))) >> 9
                setPlayPixel(hx, hy)
                setPlayPixel(tx, ty)
                setPlayPixel(mx, my)
            }
        }

        // 6. Enemy torpedoes
        for t in sim.enemyTorpedoes where t.active {
            let x = Int(t.xPix), y = Int(t.yPix)
            if t.ttl <= 1 {
                drawExpiringTorpedo(x: x, y: y)
            } else if sim.enemyLargeTorpedoes {
                setPlayPixel(x, y)
                setPlayPixel(x + 1, y)
                setPlayPixel(x, y + 1)
                setPlayPixel(x + 1, y + 1)
            } else {
                setPlayPixel(x, y)
            }
        }

        // 7. Escape capsule
        if sim.escapeCapsuleLaunched && sim.escapeCapsuleOnScreen {
            let ex = Int(sim.escapeCapsuleXPix)
            let ey = Int(sim.escapeCapsuleYPix)
            for d in -2...2 {
                setPlayPixel(ex + d, ey)
                setPlayPixel(ex, ey + d)
            }
        }

        // 8. Right Console: Long-Range Scanner / Shields / Static
        if sim.scannerFailureDuration > 0 {
            drawScannerStatic(sim: sim, frameSeed: Int(session.renderTime * 60))
        } else if sim.shieldsActive {
            drawText("SHIELDS", col: 33, row: 2)
            drawText("ON", col: 35, row: 5)
        } else {
            // Centre dot
            setPixel(256 + 31, 32, true)
            for e in sim.enemies where !e.isExploding {
                if e.xScr >= 0x60 && e.xScr < 0x9F && e.yScr >= 0x60 && e.yScr < 0x9F {
                    let rx = 256 + Int(e.xScr - 0x60)
                    let ry = Int(e.yScr - 0x60) + 1
                    setPixel(rx, ry, true)
                }
            }
        }

        // 9. Short-Range 5x5 Scanner Grid (`plot_scanner_grid`, x=256..305, y=65..114)
        for i in 0..<5 {
            drawVLine(x: 256 + 9 + i * 10, y0: 65, y1: 113)
            drawHLine(x0: 256, x1: 256 + 49, y: 74 + i * 10)
        }
        if !sim.shieldsActive && sim.scannerFailureDuration == 0 {
            for e in sim.enemies where !e.isExploding {
                if e.xScr >= 0x7D && e.xScr <= 0x81 && e.yScr >= 0x7D && e.yScr <= 0x81 {
                    let sx = 256 + Int(e.xScr - 0x7D) * 10 + Int(e.xPix >> 5)
                    let sy = 65 + Int(e.yScr - 0x7D) * 10 + Int(e.yPix >> 5)
                    setPixel(sx, sy, true)
                    setPixel(sx + 1, sy, true)
                    setPixel(sx, sy + 1, true)
                    setPixel(sx + 1, sy + 1, true)
                }
            }
        }

        // 10. Velocity Gauge (x=256+53..59, y=65..130) & Rotation Gauge (y=119..126)
        drawVLine(x: 256 + 0x35, y0: 65, y1: 130)
        drawVLine(x: 256 + 0x3B, y0: 65, y1: 130)
        let velPos = min(64, (Int(sim.velHigh) << 4) + Int(sim.velLow >> 4))
        let vy = 129 - velPos
        fillRect(256 + 0x36, vy, 5, 2, on: true)

        drawHLine(x0: 256 + 5, x1: 256 + 47, y: 0x77)
        drawHLine(x0: 256 + 5, x1: 256 + 47, y: 0x7E)
        drawVLine(x: 256 + 5, y0: 0x78, y1: 0x7D)
        drawVLine(x: 256 + 0x30, y0: 0x77, y1: 0x7D)
        // Centre pips
        fillRect(256 + 0x1A, 0x75, 2, 2, on: true)
        fillRect(256 + 0x1A, 0x7F, 2, 2, on: true)
        let rotScaled = ((Int(sim.rotation) - 0x7B) << 2) + Int(sim.rotationFraction >> 6)
        let rotAdj = rotScaled >= 0x15 ? max(0x14, rotScaled - 3) : rotScaled
        fillRect(256 + 6 + rotAdj, 0x78, 2, 6, on: true)

        // 11. ENERGY label + 4 Energy Bars (y=136..180)
        drawText("ENERGY", col: 33, row: 17, inverted: sim.energyLabelInverted)
        for b in 0..<5 {
            drawHLine(x0: 256 + 13, x1: 256 + 62, y: 0x93 + b * 8)
        }
        drawVLine(x: 256 + 12, y0: 0x93, y1: 0xB3)
        let eDiv16 = sim.energyDiv16
        for bar in 0..<4 {
            let label = Character("\(bar + 1)")
            let barY = 0x95 + (3 - bar) * 8
            // Wait: bar 4 is top (`y = $95`? Let's check line 3072: x=3 for low energy, y = $95 + x*8 -> bar 1 top `y=$95`, 2 at `$9D`, 3 at `$A5`, 4 at `$AD`!)
            let actualBarY = 0x95 + bar * 8
            drawCharAtPixel(label, px: 256 + 2, py: actualBarY - 1)
            let barStart = (3 - bar) * 50
            let fill = max(0, min(50, eDiv16 - barStart))
            if fill > 0 {
                fillRect(256 + 13, actualBarY, fill, 5, on: true)
            }
            _ = barY
        }

        // 12. Shield mode / Escape Capsule Launched
        if sim.escapeCapsuleLaunched {
            drawText("ESCAPE", col: 33, row: 23)
            drawTextAtPixel("CAPSULE", px: 260, py: 192)
            drawTextAtPixel("LAUNCHED", px: 256, py: 200)
        } else {
            let modeStr: String
            switch sim.shieldMode {
            case .on: modeStr = " ON "
            case .off: modeStr = " OFF"
            case .auto: modeStr = "AUTO"
            }
            drawText(modeStr, col: 34, row: 24)
        }

        // 13. Command Number & Score
        drawTextAtPixel("COMMAND", px: 260, py: 215)
        let cmdStr = String(format: "%02d", sim.commandNumber)
        drawTextAtPixel(cmdStr, px: sim.commandNumber >= 10 ? 276 : 280, py: 223)

        let scoreStr = String(format: "%6d", min(sim.totalScore, 999_999))
        drawText(scoreStr, col: 33, row: 30)

        if session.paused {
            fillRect(88, 114, 80, 26, on: false)
            drawHLine(x0: 88, x1: 167, y: 114)
            drawHLine(x0: 88, x1: 167, y: 139)
            drawVLine(x: 88, y0: 114, y1: 139)
            drawVLine(x: 167, y0: 114, y1: 139)
            drawText("PAUSED", col: 13, row: 15)
        }
    }

    private func drawPlot3x4(x: Int, y: Int) {
        setPlayPixel(x, y - 1)
        setPlayPixel(x - 1, y); setPlayPixel(x, y); setPlayPixel(x + 1, y)
        setPlayPixel(x - 1, y + 1); setPlayPixel(x, y + 1); setPlayPixel(x + 1, y + 1)
        setPlayPixel(x, y + 2)
    }

    private func drawExpiringTorpedo(x: Int, y: Int) {
        for dx in -1...1 {
            setPlayPixel(x + dx, y - 1)
            setPlayPixel(x + dx, y + 1)
        }
        for dx in -2...2 {
            setPlayPixel(x + dx, y)
        }
    }

    private func drawEnemyExplosion(sim: StarshipSim, enemy: EnemyShip, idx: Int) {
        let cx = Int(enemy.xPix)
        let cy = Int(enemy.yPix)
        let timer = Int(enemy.flagsOrExplosionTimer)

        // Arc segments while timer >= 27
        if timer >= 35 {
            let cache = enemy.baseClass == 0 ? sim.enemyCacheA : sim.enemyCacheB
            let angleIdx = Int(enemy.angle >> 3) & 31
            for arc in cache[angleIdx] {
                for (px, py) in EnemyData.traceArcPixels(
                    centerX: cx, centerY: cy,
                    startX: cx + Int(arc.dx), startY: cy + Int(arc.dy),
                    startAngle: arc.startAngle, length: Int(arc.length),
                    angleStep: 1, boundaryCheck: true
                ) {
                    setPlayPixel(px, py)
                }
            }
        } else if timer >= 27 {
            let configs: [(Int, Int, Int)] = [
                (timer & 0x1F, 10, 1),
                ((timer ^ 0x1F) & 0x1F, 7, 2),
                ((timer ^ 0x0F) & 0x1F, 6, -1)
            ]
            for (ang, len, step) in configs {
                for (px, py) in EnemyData.traceArcPixels(
                    centerX: cx, centerY: cy,
                    startX: cx, startY: cy,
                    startAngle: UInt8(ang), length: len,
                    angleStep: step, boundaryCheck: true
                ) {
                    setPlayPixel(px, py)
                }
            }
        }

        let slot = enemy.explosionSlot
        guard slot >= 1 && slot <= 8 else { return }
        for (pIdx, piece) in sim.enemyExplosions[slot - 1].enumerated() where piece.radiusAndRate != 0 {
            let r = Int(piece.radiusAndRate >> 2)
            let ang = pIdx & 31
            let dx = (Int(Int8(bitPattern: Math6502.sine(ang))) * r) >> 3
            let dy = (Int(Int8(bitPattern: Math6502.cosine(ang))) * r) >> 3
            let px = (cx + dx) & 0xFF
            let py = (cy + dy) & 0xFF
            guard abs(px - cx) < 32 && abs(py - cy) < 32 else { continue }
            let sz = piece.age & 0xC0
            if sz >= 0x80 {
                setPlayPixel(px, py)
            } else if sz == 0x40 {
                setPlayPixel(px, py); setPlayPixel(px + 1, py)
            } else {
                setPlayPixel(px, py); setPlayPixel(px + 1, py)
                setPlayPixel(px, py + 1); setPlayPixel(px + 1, py + 1)
            }
        }
    }

    private func drawStarshipExplosion(_ sim: StarshipSim) {
        for (i, piece) in sim.starshipExplosionPieces.enumerated() where piece.age != 0 {
            let r = Int(piece.radius)
            let ang = (64 - i) & 31
            let dx = (Int(Int8(bitPattern: Math6502.sine(ang))) * r) >> 3
            let dy = (Int(Int8(bitPattern: Math6502.cosine(ang))) * r) >> 3
            let px = (0x80 + dx) & 0xFF
            let py = (0x80 + dy) & 0xFF
            if (piece.flags & 0x80) != 0 {
                let top2 = Int((piece.age >> 6) & 3)
                let step = top2 + 1
                let len = ((top2 ^ 3) + 1) << 1 | 1
                for (ax, ay) in EnemyData.traceArcPixels(
                    centerX: px, centerY: py,
                    startX: px, startY: py,
                    startAngle: piece.flags & 0x1F, length: len,
                    angleStep: step, boundaryCheck: false
                ) {
                    setPlayPixel(ax, ay)
                }
            } else {
                let sz = piece.age & 0xC0
                if sz == 0xC0 {
                    setPlayPixel(px, py)
                } else if (sz & 0x80) != 0 {
                    setPlayPixel(px, py); setPlayPixel(px + 1, py)
                } else if sz != 0 {
                    setPlayPixel(px, py); setPlayPixel(px + 1, py)
                    setPlayPixel(px, py + 1); setPlayPixel(px + 1, py + 1)
                } else {
                    drawPlot3x4(x: px, y: py)
                }
            }
        }
    }

    private func drawScannerStatic(sim: StarshipSim, frameSeed: Int) {
        var s = UInt32(truncatingIfNeeded: (Int(sim.rng.rnd1) << 8) ^ Int(sim.rng.rnd2) ^ (frameSeed &* 0x9E37))   // the web's Int is 32 bits
        for y in 1..<64 {
            for x in 256..<319 {
                s = s &* 1664525 &+ 1013904223
                if ((s >> 29) & 1) == 1 {
                    setPixel(x, y, true)
                }
            }
        }
    }

    // MARK: - Present to 1024x768 BGRA Pixels

    public func present(scanlines: Bool, phosphor: Phosphor) -> [UInt32] {
        let fg = phosphor.tint(0xF5F5F5)
        let bg: UInt32 = 0x000000
        let fgScan: UInt32 = {
            let r = ((fg >> 16) & 0xFF) * 72 / 100
            let g = ((fg >> 8) & 0xFF) * 72 / 100
            let b = (fg & 0xFF) * 72 / 100
            return (r << 16) | (g << 8) | b
        }()

        // Nearest-neighbour 320 -> 1024 horizontally, 256 -> 768 (3x) vertically
        var xMap = [Int](repeating: 0, count: Self.outWidth)
        for ox in 0..<Self.outWidth {
            xMap[ox] = (ox * Self.width) / Self.outWidth
        }

        for oy in 0..<Self.outHeight {
            let sy = oy / 3
            let isScanRow = scanlines && (oy % 3 == 2)
            let onColor = isScanRow ? fgScan : fg
            let srcRow = sy * Self.width
            let dstRow = oy * Self.outWidth
            for ox in 0..<Self.outWidth {
                outPixels[dstRow + ox] = buffer[srcRow + xMap[ox]] ? onColor : bg
            }
        }
        return outPixels
    }
}
