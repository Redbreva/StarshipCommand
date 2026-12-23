import AppKit
import StarshipCommandCore

/// 1024x768 Hi-Res sci-fi vector & tactical bridge renderer.
enum HiResView {
    static func draw(_ p: Painter, rect g: CGRect, scale s: CGFloat, session: Session) {
        p.rectFilled(g, Painter.color(5, 8, 16))

        switch session.overlay {
        case .records:
            drawRecords(p, g, s, session)
            return
        case .controls:
            drawControls(p, g, s, session)
            return
        case .none:
            break
        }

        switch session.screen {
        case .frontiersTitle:
            drawFrontiersTitle(p, g, s, session)
        case .combatPrep:
            drawCombatPrep(p, g, s, session)
        case .playing:
            drawCombat(p, g, s, session)
        case .debriefing:
            drawDebriefing(p, g, s, session)
        case .nameEntry:
            drawNameEntry(p, g, s, session)
        }
    }

    /// "PRESS RETURN...", with the controller's button first when there is one
    private static func press(_ session: Session, _ keys: String) -> String {
        guard let pad = session.padNames else { return "PRESS " + keys }
        return "PRESS " + pad.confirm + (keys.contains(" OR ") ? ", " : " OR ") + keys
    }

    // MARK: - Starfield Backdrop

    private static func drawBackdropStars(_ p: Painter, _ g: CGRect, _ s: CGFloat) {
        var rng: UInt32 = 0x19832022
        for i in 0..<90 {
            rng = rng &* 1664525 &+ 1013904223
            let fx = CGFloat((rng >> 16) & 0x3FF) / 1024.0
            rng = rng &* 1664525 &+ 1013904223
            let fy = CGFloat((rng >> 16) & 0x3FF) / 1024.0
            let r = (i % 7 == 0 ? 1.6 : 0.9) * s
            let alpha = i % 5 == 0 ? 170 : 90
            p.circleFilled(
                CGPoint(x: g.minX + fx * g.width, y: g.minY + fy * g.height),
                r,
                Painter.color(170, 200, 255, CGFloat(alpha) / 255.0)
            )
        }
    }

    // MARK: - Frontiers Title

    private static func drawFrontiersTitle(_ p: Painter, _ g: CGRect, _ s: CGFloat, _ session: Session) {
        drawBackdropStars(p, g, s)

        // The planet, turning under the ship: its lower part is behind the key strip
        let cx = g.midX
        let across = 700 * s * CGFloat(1 + Planet.air), top = g.minY + 740 * s - across / 2, share = (g.maxY - top) / across
        let dots = min(across * abs(p.ctx.convertToDeviceSpace(CGSize(width: 1, height: 1)).width), 1600)
        let globe = Planet.shared.picture(side: Int(dots), share: Double(share), turn: session.renderTime / 240)
        p.picture(globe, at: CGPoint(x: cx, y: (top + g.maxY) / 2), width: across)

        p.text(CGPoint(x: cx, y: g.minY + 34 * s), .centerTop, "ACORNSOFT  ·  2022 EDITION", 13 * s, Painter.color(235, 90, 80))
        p.text(CGPoint(x: cx, y: g.minY + 60 * s), .centerTop, "STARSHIP COMMAND", 40 * s, Painter.color(255, 225, 90))
        p.line(CGPoint(x: cx - 260 * s, y: g.minY + 112 * s), CGPoint(x: cx + 260 * s, y: g.minY + 112 * s), 1.5 * s, Painter.color(70, 140, 210, 0.7))

        let story = "The frontiers of space are frequently penetrated by hostile alien ships. These are tackled by battle starships, the command of which is given to deserving captains from the Star-Fleet."
        _ = p.wrappedText(story, in: CGRect(x: cx - 326 * s, y: g.minY + 128 * s, width: 652 * s, height: 82 * s), size: 14.5 * s, lineHeight: 23 * s, color: Painter.color(220, 230, 248), align: .centerTop)

        // The first starship of the fleet, in the planet's sunlight
        let ship = CGPoint(x: cx, y: g.minY + 324 * s), px = 235 * s / Art.shipSpan
        drawPlumes(p, type: 0, center: ship, px: px, speed: 1.6, time: session.renderTime)
        p.picture(Art.titleShip, at: ship, width: 235 * s)

        p.ctx.saveGState()
        p.ctx.setShadow(offset: .zero, blur: 9 * s, color: Painter.color(0, 4, 14))
        for _ in 0..<2 {
            p.text(CGPoint(x: cx, y: g.minY + 662 * s), .centerTop, press(session, "RETURN OR F1 TO BEGIN YOUR FIRST COMMAND"), 17 * s, Painter.color(255, 240, 140))
            p.text(CGPoint(x: cx, y: g.minY + 712 * s), .centerTop, "2022 EDITION BY TOBYLOBSTER  ·  MACOS NATIVE EDITION", 12 * s, Painter.color(170, 192, 228))
        }
        p.ctx.restoreGState()
    }

    // MARK: - Combat Preparation

    private static func drawCombatPrep(_ p: Painter, _ g: CGRect, _ s: CGFloat, _ session: Session) {
        drawBackdropStars(p, g, s)
        let cx = g.midX
        p.text(CGPoint(x: cx, y: g.minY + 36 * s), .centerTop, "COMBAT PREPARATION", 30 * s, Painter.color(255, 225, 90))
        p.line(CGPoint(x: cx - 320 * s, y: g.minY + 80 * s), CGPoint(x: cx + 320 * s, y: g.minY + 80 * s), 1.5 * s, Painter.color(70, 130, 200))

        let sim = session.sim
        let rows: [(String, String, String, Bool)] = [
            ("0 / F6", "VIEW STARSHIP CONTROLS", "BRIEFING", false),
            ("1 / F5", "VIEW STAR-FLEET RECORDS", "HALL OF FAME", false),
            ("2 / 3", "SOUND EFFECTS", session.soundEnabled ? "ENABLED" : "DISABLED", session.soundEnabled),
            ("4 / 5", "STARSHIP TORPEDOES", sim.starshipLargeTorpedoes ? "LARGE" : "SMALL", sim.starshipLargeTorpedoes),
            ("6 / 7", "ENEMY TORPEDOES", sim.enemyLargeTorpedoes ? "LARGE" : "SMALL", sim.enemyLargeTorpedoes),
            ("8 / 9", "FLIGHT CONTROL INPUT", session.controlMode == .keys ? "KEYBOARD" : "JOYSTICK", session.controlMode == .joystick)
        ]

        var y = g.minY + 118 * s
        for (key, label, value, highlight) in rows {
            let box = CGRect(x: cx - 340 * s, y: y, width: 680 * s, height: 64 * s)
            p.rectFilled(box, Painter.color(16, 24, 42, 0.92), radius: 8 * s)
            p.rectStroke(box, 1.5 * s, Painter.color(60, 100, 165, 0.7), radius: 8 * s)

            let badge = CGRect(x: box.minX + 16 * s, y: box.minY + 16 * s, width: 92 * s, height: 32 * s)
            p.rectFilled(badge, Painter.color(35, 52, 85), radius: 5 * s)
            p.text(CGPoint(x: badge.midX, y: badge.midY), .centerCenter, key, 13 * s, Painter.color(255, 230, 130))

            p.text(CGPoint(x: box.minX + 128 * s, y: box.midY - 9 * s), .leftTop, label, 16 * s, Painter.color(225, 232, 248))

            let pillCol = highlight ? Painter.color(45, 135, 210) : Painter.color(40, 56, 82)
            let pill = CGRect(x: box.maxX - 164 * s, y: box.minY + 14 * s, width: 146 * s, height: 36 * s)
            p.rectFilled(pill, pillCol, radius: 6 * s)
            p.text(CGPoint(x: pill.midX, y: pill.midY), .centerCenter, value, 14 * s, Painter.white)
            y += 80 * s
        }

        p.text(CGPoint(x: cx, y: g.minY + 650 * s), .centerTop, press(session, "RETURN OR F1 TO LAUNCH STARSHIP"), 18 * s, Painter.color(110, 245, 160))
        p.text(CGPoint(x: cx, y: g.minY + 686 * s), .centerTop, "USE NUMBER KEYS 2-9 OR THE STRIP BELOW TO CHANGE OPTIONS", 12 * s, Painter.color(150, 175, 215))
        if let pad = session.padNames {
            p.text(CGPoint(x: cx, y: g.minY + 712 * s), .centerTop, "\(pad.help) KEY LIST  ·  \(pad.scores) HI-SCORES  ·  \(pad.back) BACK", 12 * s, Painter.color(255, 228, 120))
        }
    }

    // MARK: - Controls & Records & Name Entry

    private static func drawControls(_ p: Painter, _ g: CGRect, _ s: CGFloat, _ session: Session) {
        drawBackdropStars(p, g, s)
        let cx = g.midX
        p.text(CGPoint(x: cx, y: g.minY + 34 * s), .centerTop, "STARSHIP CONTROLS", 28 * s, Painter.color(255, 225, 90))
        p.line(CGPoint(x: cx - 360 * s, y: g.minY + 76 * s), CGPoint(x: cx + 360 * s, y: g.minY + 76 * s), 1.5 * s, Painter.color(70, 130, 200))

        let groups: [(String, [(String, String)])] = [
            ("FLIGHT & WEAPONS", [
                ("Z / ←", "Rotate Port (Left)"),
                ("X / →", "Rotate Starboard (Right)"),
                (": / M / ↑", "Main Thrusters"),
                ("/ / , / ↓", "Retro Brakes"),
                ("RETURN / N / SPACE", "Fire Torpedo Burst"),
                ("F  /  G", "Launch Escape Capsule (Port / Starboard)")
            ]),
            ("SYSTEMS & DAMPERS", [
                ("B  (F4 cycles)", "Shields ON / Scanners OFF (4x Armour)"),
                ("V", "Scanners ON / Shields OFF"),
                ("C", "Auto-Changeover (Shields on Contact)"),
                ("1 / 2  (or F7)", "Rotation Dampers ON / OFF"),
                ("3 / 4  (or F9)", "Velocity Dampers ON / OFF"),
                ("P / F2", "Pause / Resume Combat"),
                ("T  /  O", "30 or 60 Frames a Second  /  BBC Screen Colour")
            ]),
            ("CONTROLLER (XBOX / PLAYSTATION)", [
                ("LEFT STICK / D-PAD", "Rotate & Thrust / Brake"),
                ("RT / R2 · LT / L2", "Thrust · Brake"),
                ("MENU / OPTIONS", "Start the Game · Pause / Resume"),
                ("RB / R1 / A / CROSS", "Fire Torpedoes (A / Cross also Starts)"),
                ("X / B / Y", "Rot Damper · Vel Damper · Auto Shields"),
                ("LB + L3 / R3", "Escape Capsule Port / Starboard")
            ])
        ]

        var y = g.minY + 90 * s
        for (heading, rows) in groups {
            let h = CGFloat(rows.count) * 24 * s + 42 * s
            let card = CGRect(x: cx - 370 * s, y: y, width: 740 * s, height: h)
            p.rectFilled(card, Painter.color(14, 21, 38, 0.92), radius: 8 * s)
            p.rectStroke(card, 1.2 * s, Painter.color(55, 95, 160, 0.65), radius: 8 * s)
            p.text(CGPoint(x: card.minX + 18 * s, y: y + 12 * s), .leftTop, heading, 13 * s, Painter.color(90, 200, 255))

            var ry = y + 36 * s
            for (k, desc) in rows {
                p.text(CGPoint(x: card.minX + 20 * s, y: ry), .leftTop, k, 13 * s, Painter.color(255, 228, 120))
                p.text(CGPoint(x: card.minX + 250 * s, y: ry), .leftTop, desc, 13 * s, Painter.color(225, 232, 248))
                ry += 24 * s
            }
            y += h + 10 * s
        }

        p.text(CGPoint(x: cx, y: g.minY + 704 * s), .centerTop, press(session, "RETURN OR ESC TO RETURN"), 14 * s, Painter.color(170, 205, 245))
    }

    private static func drawRecords(_ p: Painter, _ g: CGRect, _ s: CGFloat, _ session: Session) {
        drawBackdropStars(p, g, s)
        let cx = g.midX
        p.text(CGPoint(x: cx, y: g.minY + 38 * s), .centerTop, "STAR-FLEET RECORDS", 30 * s, Painter.color(255, 225, 90))
        p.text(CGPoint(x: cx, y: g.minY + 82 * s), .centerTop, "MOST HIGHLY RATED PAST COMMANDERS OF THE FLEET", 14 * s, Painter.color(150, 195, 245))

        let table = CGRect(x: cx - 320 * s, y: g.minY + 126 * s, width: 640 * s, height: 488 * s)
        p.rectFilled(table, Painter.color(12, 18, 34, 0.94), radius: 10 * s)
        p.rectStroke(table, 1.5 * s, Painter.color(70, 120, 190, 0.7), radius: 10 * s)

        let hdr = CGRect(x: table.minX, y: table.minY, width: table.width, height: 42 * s)
        p.rectFilled(hdr, Painter.color(26, 42, 74), radius: 8 * s)
        p.text(CGPoint(x: table.minX + 34 * s, y: hdr.midY - 8 * s), .leftTop, "RANK", 13 * s, Painter.color(160, 205, 255))
        p.text(CGPoint(x: table.minX + 120 * s, y: hdr.midY - 8 * s), .leftTop, "COMMANDER", 13 * s, Painter.color(160, 205, 255))
        p.text(CGPoint(x: table.maxX - 36 * s, y: hdr.midY - 8 * s), .rightTop, "RATING", 13 * s, Painter.color(160, 205, 255))

        for i in 0..<8 {
            let rowRect = CGRect(x: table.minX + 12 * s, y: table.minY + 52 * s + CGFloat(i) * 53 * s, width: table.width - 24 * s, height: 46 * s)
            let isHighlight = session.lastHighScoreRank == i
            let rowBg = isHighlight ? Painter.color(45, 95, 155, 0.55) : (i % 2 == 0 ? Painter.color(20, 30, 52, 0.7) : Painter.color(15, 22, 40, 0.7))
            p.rectFilled(rowRect, rowBg, radius: 6 * s)
            if isHighlight {
                p.rectStroke(rowRect, 1.5 * s, Painter.color(255, 225, 90), radius: 6 * s)
            }
            p.text(CGPoint(x: rowRect.minX + 24 * s, y: rowRect.midY - 9 * s), .leftTop, "#\(i + 1)", 16 * s, Painter.color(255, 220, 100))
            if i < session.records.entries.count {
                let e = session.records.entries[i]
                p.text(CGPoint(x: rowRect.minX + 108 * s, y: rowRect.midY - 9 * s), .leftTop, e.name, 16 * s, Painter.white)
                p.text(CGPoint(x: rowRect.maxX - 24 * s, y: rowRect.midY - 9 * s), .rightTop, String(format: "%06d", e.score), 16 * s, Painter.color(110, 245, 165))
            } else {
                p.text(CGPoint(x: rowRect.minX + 108 * s, y: rowRect.midY - 9 * s), .leftTop, "-------------", 16 * s, Painter.color(85, 100, 130))
                p.text(CGPoint(x: rowRect.maxX - 24 * s, y: rowRect.midY - 9 * s), .rightTop, "------", 16 * s, Painter.color(85, 100, 130))
            }
        }

        p.text(CGPoint(x: cx, y: g.minY + 678 * s), .centerTop, press(session, "RETURN OR ESC TO CONTINUE"), 15 * s, Painter.color(170, 205, 245))
    }

    private static func drawNameEntry(_ p: Painter, _ g: CGRect, _ s: CGFloat, _ session: Session) {
        drawBackdropStars(p, g, s)
        let cx = g.midX
        p.text(CGPoint(x: cx, y: g.minY + 120 * s), .centerTop, "NEW STAR-FLEET RECORD!", 32 * s, Painter.color(255, 225, 90))
        let score = session.latestDebrief?.totalScore ?? session.sim.totalScore
        p.text(CGPoint(x: cx, y: g.minY + 178 * s), .centerTop, "FINAL RATING: \(score) PTS", 20 * s, Painter.color(110, 245, 165))

        let box = CGRect(x: cx - 260 * s, y: g.minY + 260 * s, width: 520 * s, height: 150 * s)
        p.rectFilled(box, Painter.color(16, 24, 42, 0.94), radius: 10 * s)
        p.rectStroke(box, 1.5 * s, Painter.color(80, 150, 230), radius: 10 * s)
        p.text(CGPoint(x: cx, y: box.minY + 24 * s), .centerTop, "ENTER YOUR NAME FOR STAR-FLEET RECORDS", 15 * s, Painter.color(200, 220, 250))

        let field = CGRect(x: cx - 180 * s, y: box.minY + 68 * s, width: 360 * s, height: 50 * s)
        p.rectFilled(field, Painter.color(8, 12, 22), radius: 6 * s)
        p.rectStroke(field, 1.5 * s, Painter.color(255, 225, 90), radius: 6 * s)
        let cursor = Int(session.renderTime * 3) % 2 == 0 ? "_" : ""
        p.text(CGPoint(x: field.midX, y: field.midY), .centerCenter, session.enteredName + cursor, 24 * s, Painter.white)

        p.text(CGPoint(x: cx, y: g.minY + 470 * s), .centerTop, "TYPE NAME (MAX 13 CHARS) AND PRESS RETURN", 14 * s, Painter.color(160, 190, 230))
        if let pad = session.padNames {
            p.text(CGPoint(x: cx, y: g.minY + 504 * s), .centerTop, "UP / DOWN LETTER  ·  \(pad.confirm) NEXT  ·  \(pad.back) RUB OUT  ·  \(pad.start) DONE", 14 * s, Painter.color(255, 228, 120))
        }
    }

    // MARK: - Debriefing & 2022 Awards

    private static func drawDebriefing(_ p: Painter, _ g: CGRect, _ s: CGFloat, _ session: Session) {
        drawBackdropStars(p, g, s)
        guard let d = session.latestDebrief else { return }
        let ship = ShipData.ship(forType: d.starshipType)

        // Fleet ribbon of starships across top
        let ribbon = CGRect(x: g.minX + 36 * s, y: g.minY + 22 * s, width: g.width - 72 * s, height: 52 * s)
        p.rectFilled(ribbon, Painter.color(14, 22, 38, 0.9), radius: 8 * s)
        p.rectStroke(ribbon, 1 * s, Painter.color(70, 120, 190, 0.6), radius: 8 * s)
        for i in 0..<11 {
            let sx = ribbon.minX + 52 * s + CGFloat(i) * ((ribbon.width - 104 * s) / 10.0)
            drawHiResStarship(p, center: CGPoint(x: sx, y: ribbon.midY), pixelScale: 1.8 * s, type: d.starshipType)
        }

        let cx = g.midX
        p.text(CGPoint(x: cx, y: g.minY + 96 * s), .centerTop, String(format: "STARSHIP COMMAND %02d  ·  %@", d.commandNumber, ship.name), 26 * s, Painter.color(255, 225, 90))

        let reportCard = CGRect(x: cx - 370 * s, y: g.minY + 148 * s, width: 740 * s, height: 320 * s)
        p.rectFilled(reportCard, Painter.color(14, 21, 38, 0.94), radius: 10 * s)
        p.rectStroke(reportCard, 1.5 * s, Painter.color(70, 120, 195, 0.7), radius: 10 * s)

        var y = reportCard.minY + 26 * s
        let statusCol = d.survived ? Painter.color(110, 245, 165) : Painter.color(255, 110, 100)
        y = p.wrappedText(d.statusLines.joined(separator: " "), in: CGRect(x: reportCard.minX + 32 * s, y: y, width: reportCard.width - 64 * s, height: 60 * s), size: 17 * s, lineHeight: 26 * s, color: statusCol, align: .centerTop)

        y += 16 * s
        y = p.wrappedText(d.experienceText, in: CGRect(x: reportCard.minX + 32 * s, y: y, width: reportCard.width - 64 * s, height: 60 * s), size: 16 * s, lineHeight: 25 * s, color: Painter.white, align: .centerTop)

        if let auth = d.authoritiesText {
            y += 18 * s
            _ = p.wrappedText(auth, in: CGRect(x: reportCard.minX + 36 * s, y: y, width: reportCard.width - 72 * s, height: 90 * s), size: 16 * s, lineHeight: 25 * s, color: Painter.color(185, 218, 255), align: .centerTop)
        }

        if let award = d.awardText {
            let awardCard = CGRect(x: cx - 370 * s, y: g.minY + 492 * s, width: 740 * s, height: 120 * s)
            p.rectFilled(awardCard, Painter.color(32, 26, 12, 0.95), radius: 10 * s)
            p.rectStroke(awardCard, 2 * s, Painter.color(240, 195, 70), radius: 10 * s)
            p.text(CGPoint(x: cx, y: awardCard.minY + 18 * s), .centerTop, "STAR-FLEET COMMENDATION BOARD", 13 * s, Painter.color(255, 210, 90))
            _ = p.wrappedText(award, in: CGRect(x: awardCard.minX + 28 * s, y: awardCard.minY + 46 * s, width: awardCard.width - 56 * s, height: 64 * s), size: 17 * s, lineHeight: 26 * s, color: Painter.color(255, 245, 210), align: .centerTop)
        }

        let prompt = press(session, d.allowedAnotherCommand ? "RETURN OR F1 FOR NEXT COMMAND" : "RETURN TO CONTINUE")
        p.text(CGPoint(x: cx, y: g.minY + 670 * s), .centerTop, prompt, 18 * s, Painter.color(255, 235, 110))
    }

    // MARK: - Hi-Res Tactical Combat & Bridge Console

    private static func drawCombat(_ p: Painter, _ g: CGRect, _ s: CGFloat, _ session: Session) {
        let sim = session.sim
        let vpSize = 768 * s
        let vp = CGRect(x: g.minX, y: g.minY, width: vpSize, height: vpSize)
        let console = CGRect(x: vp.maxX, y: g.minY, width: 256 * s, height: vpSize)

        // Viewport space backdrop & subtle tactical reticle
        p.ctx.saveGState()
        p.ctx.clip(to: vp)
        p.rectFilled(vp, Painter.color(4, 7, 15))
        let center = CGPoint(x: vp.midX, y: vp.midY)
        p.circleStroke(center, 140 * s, 1 * s, Painter.color(40, 80, 130, 0.25))
        p.circleStroke(center, 270 * s, 1 * s, Painter.color(40, 80, 130, 0.18))
        p.line(CGPoint(x: center.x - 16 * s, y: center.y), CGPoint(x: center.x + 16 * s, y: center.y), 1 * s, Painter.color(70, 150, 210, 0.22))
        p.line(CGPoint(x: center.x, y: center.y - 16 * s), CGPoint(x: center.x, y: center.y + 16 * s), 1 * s, Painter.color(70, 150, 210, 0.22))

        // 1. Stars (256x256 -> 768x768 = 3x)
        for star in sim.stars {
            let sx = vp.minX + CGFloat(star.xPix) * 3.0 * s
            let sy = vp.minY + CGFloat(star.yPix) * 3.0 * s
            p.circleFilled(CGPoint(x: sx, y: sy), 1.6 * s, Painter.color(205, 225, 255, 0.9))
        }

        // 2. Starship or Starship Explosion
        if !sim.starshipHasExploded {
            let rotRate = Int(sim.rotation) - 0x80
            let speed = CGFloat(sim.velHigh) + CGFloat(sim.velLow) / 256
            drawHiResStarship(p, center: center, pixelScale: 3.0 * s, type: sim.starshipType, speed: speed, rotRate: rotRate, shieldsOn: sim.shieldsActive, time: session.renderTime)
        } else {
            drawHiResStarshipExplosion(p, vp: vp, s: s, sim: sim)
        }

        // 3. Enemies & Enemy Explosions
        for (idx, enemy) in sim.enemies.enumerated() {
            if enemy.isExploding {
                if enemy.onScreen || enemy.prevOnScreen {
                    drawHiResEnemyExplosion(p, vp: vp, s: s, sim: sim, enemy: enemy, idx: idx)
                }
            } else if enemy.onScreen && !enemy.isCloaked {
                drawHiResEnemy(p, vp: vp, s: s, sim: sim, enemy: enemy)
            }
        }

        // 4. Starship Torpedoes
        for t in sim.starshipTorpedoes where t.active {
            let hx = vp.minX + CGFloat(t.headXPix) * 3.0 * s
            let hy = vp.minY + CGFloat(t.headYPix) * 3.0 * s
            if t.ttl <= 1 {
                p.circleFilled(CGPoint(x: hx, y: hy), 9 * s, Painter.color(120, 230, 255, 0.35))
                p.circleStroke(CGPoint(x: hx, y: hy), 7 * s, 2 * s, Painter.color(200, 250, 255))
            } else {
                let tx = vp.minX + CGFloat(t.tailXPix) * 3.0 * s
                let ty = vp.minY + CGFloat(t.tailYPix) * 3.0 * s
                let rad = sim.starshipLargeTorpedoes ? 5.0 * s : 2.6 * s
                p.line(CGPoint(x: tx, y: ty), CGPoint(x: hx, y: hy), rad * 1.4, Painter.color(80, 220, 255, 0.45), cap: .round)
                p.line(CGPoint(x: tx, y: ty), CGPoint(x: hx, y: hy), rad * 0.7, Painter.color(230, 252, 255), cap: .round)
                p.circleFilled(CGPoint(x: hx, y: hy), rad, Painter.white)
            }
        }

        // 5. Enemy Torpedoes
        for t in sim.enemyTorpedoes where t.active {
            let x = vp.minX + CGFloat(t.xPix) * 3.0 * s
            let y = vp.minY + CGFloat(t.yPix) * 3.0 * s
            if t.ttl <= 1 {
                p.circleFilled(CGPoint(x: x, y: y), 8 * s, Painter.color(255, 140, 60, 0.4))
                p.circleStroke(CGPoint(x: x, y: y), 6 * s, 1.8 * s, Painter.color(255, 220, 120))
            } else if sim.enemyLargeTorpedoes {
                p.circleFilled(CGPoint(x: x, y: y), 6.0 * s, Painter.color(255, 90, 40, 0.45))
                p.circleFilled(CGPoint(x: x, y: y), 3.2 * s, Painter.color(255, 225, 130))
            } else {
                p.circleFilled(CGPoint(x: x, y: y), 3.5 * s, Painter.color(255, 110, 50, 0.45))
                p.circleFilled(CGPoint(x: x, y: y), 2.0 * s, Painter.color(255, 210, 120))
            }
        }

        // 6. Escape Capsule
        if sim.escapeCapsuleLaunched && sim.escapeCapsuleOnScreen {
            let ex = vp.minX + CGFloat(sim.escapeCapsuleXPix) * 3.0 * s
            let ey = vp.minY + CGFloat(sim.escapeCapsuleYPix) * 3.0 * s
            let pulse = Int(session.renderTime * 8) % 2 == 0
            p.circleFilled(CGPoint(x: ex, y: ey), 10 * s, Painter.color(80, 255, 180, pulse ? 0.35 : 0.15))
            p.line(CGPoint(x: ex - 7 * s, y: ey), CGPoint(x: ex + 7 * s, y: ey), 2.5 * s, Painter.color(140, 255, 200))
            p.line(CGPoint(x: ex, y: ey - 7 * s), CGPoint(x: ex, y: ey + 7 * s), 2.5 * s, Painter.color(140, 255, 200))
        }

        if session.paused {
            let pb = CGRect(x: vp.midX - 110 * s, y: vp.midY - 34 * s, width: 220 * s, height: 68 * s)
            p.rectFilled(pb, Painter.premultiplied(8, 12, 24, 220), radius: 8 * s)
            p.rectStroke(pb, 2 * s, Painter.color(255, 225, 90), radius: 8 * s)
            p.text(CGPoint(x: pb.midX, y: pb.midY), .centerCenter, "PAUSED", 26 * s, Painter.color(255, 230, 100))
        }
        p.ctx.restoreGState()

        // Right Bridge Console (256x768)
        drawBridgeConsole(p, console: console, s: s, session: session)
    }

    /// A starship, always pointing up: in this game the universe turns round it. `pixelScale` is a BBC sprite pixel.
    private static func drawHiResStarship(
        _ p: Painter, center: CGPoint, pixelScale px: CGFloat, type: Int,
        speed: CGFloat = 0, rotRate: Int = 0, shieldsOn: Bool = false, time: Double = 0
    ) {
        // The sprite's middle column is half a pixel left of the middle of the screen
        let c = CGPoint(x: center.x - 0.5 * px, y: center.y)
        if speed > 0 { drawPlumes(p, type: type, center: c, px: px, speed: speed, time: time) }

        // The jets that turn it
        if rotRate != 0 {
            let side: CGFloat = rotRate > 0 ? -1 : 1
            for (x, y) in [(side * 7.4, -5.0), (-side * 7.4, 5.0)] as [(CGFloat, CGFloat)] {
                p.glow(CGPoint(x: c.x + x * px, y: c.y + y * px), 2.2 * px, [(0, Painter.color(225, 246, 255, 0.9)), (0.35, Painter.color(130, 215, 255, 0.5)), (1, Painter.color(80, 170, 255, 0))])
            }
        }

        p.picture(Art.ships[type % Art.ships.count], at: c, width: Art.shipSpan * px)

        if shieldsOn {
            let r = 11.8 * px
            p.glow(center, r, [(0, Painter.color(60, 190, 255, 0.05)), (0.7, Painter.color(60, 195, 255, 0.10)), (0.93, Painter.color(95, 220, 255, 0.36)), (1, Painter.color(150, 240, 255, 0.05))])
            p.circleStroke(center, r, 0.5 * px, Painter.color(125, 232, 255, 0.8))
        }
    }

    /// The fire of a starship's engines, longer the faster it goes
    private static func drawPlumes(_ p: Painter, type: Int, center c: CGPoint, px: CGFloat, speed: CGFloat, time: Double) {
        // The first starship's fire is green, like the glow in its engine
        let green = type % Art.engines.count == 0
        let (hot, warm, cool) = green
            ? (Painter.color(236, 255, 232, 0.95), Painter.color(110, 255, 130, 0.62), Painter.color(40, 210, 80, 0))
            : (Painter.color(234, 250, 255, 0.95), Painter.color(85, 190, 255, 0.60), Painter.color(40, 120, 255, 0))
        for (i, e) in Art.engines[type % Art.engines.count].enumerated() {
            let flicker = 1 + 0.10 * CGFloat(sin(time * 41 + Double(i) * 2.1) + 0.6 * sin(time * 67 + Double(i)))
            let r = max(e.r, 0.55) * px, length = (1.6 + speed * 1.35) * (0.55 + 0.45 * max(e.r, 0.55)) * px * flicker
            let at = CGPoint(x: c.x + e.x * px, y: c.y - e.y * px)
            p.ctx.saveGState()
            p.ctx.clip(to: CGRect(x: at.x - 4 * r, y: at.y - r, width: 8 * r, height: length + 6 * r))
            p.glow(at, r * 1.7, [(0, warm), (1, cool)], stretch: max(length / (r * 1.7), 1))
            p.glow(at, r * 0.8, [(0, hot), (0.45, hot), (1, cool)], stretch: max(length * 0.7 / (r * 0.8), 1))
            p.ctx.restoreGState()
        }
    }

    private static func drawHiResEnemy(_ p: Painter, vp: CGRect, s: CGFloat, sim: StarshipSim, enemy: EnemyShip) {
        // The nearest of its pictures, turned the last few degrees
        let design = Art.attackers[(max(sim.enemyPairIndex, 0) * 2 + enemy.baseClass) % Art.attackers.count]
        let steps = 256 / Art.turns, k = (Int(enemy.angle) + steps / 2) / steps
        let rest = CGFloat(Int(enemy.angle) - k * steps) * 2 * .pi / 256
        let at = CGPoint(x: vp.minX + CGFloat(enemy.xPix) * 3 * s, y: vp.minY + CGFloat(enemy.yPix) * 3 * s)
        p.picture(design[k % Art.turns], at: at, width: Art.attackerSpan * 3 * s, turned: rest)
    }

    private static func drawHiResEnemyExplosion(_ p: Painter, vp: CGRect, s: CGFloat, sim: StarshipSim, enemy: EnemyShip, idx: Int) {
        let cx = Int(enemy.xPix)
        let cy = Int(enemy.yPix)
        let timer = Int(enemy.flagsOrExplosionTimer)
        let screenCenter = CGPoint(x: vp.minX + CGFloat(cx) * 3.0 * s, y: vp.minY + CGFloat(cy) * 3.0 * s)

        let progress = 1.0 - CGFloat(timer) / 37.0
        if progress < 0.65 {
            p.circleStroke(screenCenter, (8 + progress * 48) * s, 2.2 * s, Painter.color(255, 190, 80, (1.0 - progress / 0.65) * 0.7))
        }

        if timer >= 27 {
            let configs: [(Int, Int, Int)] = [
                (timer & 0x1F, 10, 1),
                ((timer ^ 0x1F) & 0x1F, 7, 2),
                ((timer ^ 0x0F) & 0x1F, 6, -1)
            ]
            for (ang, len, step) in configs {
                let pts = EnemyData.traceArcPixels(centerX: cx, centerY: cy, startX: cx, startY: cy, startAngle: UInt8(ang), length: len, angleStep: step, boundaryCheck: true)
                for pt in pts {
                    p.circleFilled(CGPoint(x: vp.minX + CGFloat(pt.0) * 3.0 * s, y: vp.minY + CGFloat(pt.1) * 3.0 * s), 2.0 * s, Painter.color(255, 220, 140))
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
            let rad = (sz >= 0x80 ? 1.8 : (sz == 0x40 ? 2.5 : 3.4)) * s
            let col = piece.age < 128 ? Painter.color(255, 235, 160) : Painter.color(255, 115, 45)
            p.circleFilled(CGPoint(x: vp.minX + CGFloat(px) * 3.0 * s, y: vp.minY + CGFloat(py) * 3.0 * s), rad, col)
        }
    }

    private static func drawHiResStarshipExplosion(_ p: Painter, vp: CGRect, s: CGFloat, sim: StarshipSim) {
        let center = CGPoint(x: vp.midX, y: vp.midY)
        let progress = 1.0 - CGFloat(sim.starshipExplosionCountdown) / 80.0
        if progress < 0.7 {
            p.circleStroke(center, (16 + progress * 160) * s, 3.0 * s, Painter.color(255, 175, 70, (1.0 - progress / 0.7) * 0.65))
        }
        for (i, piece) in sim.starshipExplosionPieces.enumerated() where piece.age != 0 {
            let r = Int(piece.radius)
            let ang = (64 - i) & 31
            let dx = (Int(Int8(bitPattern: Math6502.sine(ang))) * r) >> 3
            let dy = (Int(Int8(bitPattern: Math6502.cosine(ang))) * r) >> 3
            let px = (0x80 + dx) & 0xFF
            let py = (0x80 + dy) & 0xFF
            let pt = CGPoint(x: vp.minX + CGFloat(px) * 3.0 * s, y: vp.minY + CGFloat(py) * 3.0 * s)
            if (piece.flags & 0x80) != 0 {
                p.circleFilled(pt, 4.5 * s, Painter.color(140, 215, 255))
            } else {
                let col = piece.age < 128 ? Painter.color(255, 240, 170) : Painter.color(255, 110, 40)
                p.circleFilled(pt, 2.8 * s, col)
            }
        }
    }

    private static func drawBridgeConsole(_ p: Painter, console c: CGRect, s: CGFloat, session: Session) {
        let sim = session.sim
        p.rectFilled(c, Painter.color(14, 19, 32))
        p.line(CGPoint(x: c.minX, y: c.minY), CGPoint(x: c.minX, y: c.maxY), 2 * s, Painter.color(55, 90, 145))

        // 1. Long-Range Scanner Card (top)
        let lrs = CGRect(x: c.minX + 14 * s, y: c.minY + 14 * s, width: c.width - 28 * s, height: 196 * s)
        p.rectFilled(lrs, Painter.color(6, 10, 20), radius: 8 * s)
        p.rectStroke(lrs, 1.5 * s, Painter.color(65, 110, 175), radius: 8 * s)

        if sim.scannerFailureDuration > 0 {
            var seed = UInt32(truncatingIfNeeded: Int(sim.rng.rnd1) * 257 + Int(session.renderTime * 60) * 1973)
            for _ in 0..<240 {
                seed = seed &* 1664525 &+ 1013904223
                let rx = lrs.minX + 8 * s + CGFloat((seed >> 16) % 210) * s
                seed = seed &* 1664525 &+ 1013904223
                let ry = lrs.minY + 8 * s + CGFloat((seed >> 16) % 180) * s
                p.rectFilled(CGRect(x: rx, y: ry, width: 3 * s, height: 2 * s), Painter.color(190, 215, 255, 0.7))
            }
            p.text(CGPoint(x: lrs.midX, y: lrs.midY), .centerCenter, "SCANNER STATIC", 14 * s, Painter.color(255, 95, 85))
        } else if sim.shieldsActive {
            p.circleFilled(CGPoint(x: lrs.midX, y: lrs.midY - 10 * s), 44 * s, Painter.color(50, 180, 255, 0.16))
            p.circleStroke(CGPoint(x: lrs.midX, y: lrs.midY - 10 * s), 44 * s, 2 * s, Painter.color(95, 225, 255))
            p.text(CGPoint(x: lrs.midX, y: lrs.midY - 14 * s), .centerCenter, "SHIELDS", 16 * s, Painter.color(140, 238, 255))
            p.text(CGPoint(x: lrs.midX, y: lrs.midY + 8 * s), .centerCenter, "ACTIVE", 14 * s, Painter.white)
        } else {
            p.text(CGPoint(x: lrs.minX + 10 * s, y: lrs.minY + 6 * s), .leftTop, "LONG RANGE", 10 * s, Painter.color(110, 165, 215))
            let grid = lrs.insetBy(dx: 16 * s, dy: 22 * s)
            let center = CGPoint(x: grid.midX, y: grid.midY + 4 * s)
            let radius = 70 * s
            p.circleStroke(center, radius, 1 * s, Painter.color(45, 120, 85, 0.45))
            p.circleStroke(center, 35 * s, 1 * s, Painter.color(45, 120, 85, 0.45))
            // Central 5x5-screen Short-Range Scanner footprint
            let srBoxSize = (5.0 / 31.0) * radius
            p.rectStroke(
                CGRect(x: center.x - srBoxSize * 0.5, y: center.y - srBoxSize * 0.5, width: srBoxSize, height: srBoxSize),
                1 * s,
                Painter.color(85, 175, 235, 0.4)
            )
            p.circleFilled(center, 3 * s, Painter.color(180, 240, 255))
            for e in sim.enemies where !e.isExploding {
                if e.xScr >= 0x60 && e.xScr < 0x9F && e.yScr >= 0x60 && e.yScr < 0x9F {
                    let dx = CGFloat(Int(e.xScr) - 0x7F) / 31.0 * radius
                    let dy = CGFloat(Int(e.yScr) - 0x7F) / 31.0 * radius
                    let bx = center.x + dx
                    let by = center.y + dy
                    let col = e.baseClass == 0 ? Painter.color(255, 110, 75) : Painter.color(80, 255, 195)
                    p.circleFilled(CGPoint(x: bx, y: by), 3.0 * s, col)
                }
            }
        }

        // 2. Short-Range 5x5 Grid + Velocity Gauge
        let sr = CGRect(x: c.minX + 14 * s, y: lrs.maxY + 14 * s, width: 165 * s, height: 165 * s)
        p.rectFilled(sr, Painter.color(6, 10, 20), radius: 6 * s)
        p.rectStroke(sr, 1.2 * s, Painter.color(65, 110, 175), radius: 6 * s)
        for i in 1..<5 {
            let x = sr.minX + CGFloat(i) * (sr.width / 5.0)
            let y = sr.minY + CGFloat(i) * (sr.height / 5.0)
            p.line(CGPoint(x: x, y: sr.minY), CGPoint(x: x, y: sr.maxY), 1 * s, Painter.color(40, 75, 115, 0.6))
            p.line(CGPoint(x: sr.minX, y: y), CGPoint(x: sr.maxX, y: y), 1 * s, Painter.color(40, 75, 115, 0.6))
        }
        p.rectStroke(CGRect(x: sr.minX + sr.width * 0.4, y: sr.minY + sr.height * 0.4, width: sr.width * 0.2, height: sr.height * 0.2), 1.2 * s, Painter.color(95, 195, 255, 0.55))
        if !sim.shieldsActive && sim.scannerFailureDuration == 0 {
            for e in sim.enemies where !e.isExploding {
                if e.xScr >= 0x7D && e.xScr <= 0x81 && e.yScr >= 0x7D && e.yScr <= 0x81 {
                    let fx = (CGFloat(e.xScr - 0x7D) + CGFloat(e.xPix) / 256.0) / 5.0
                    let fy = (CGFloat(e.yScr - 0x7D) + CGFloat(e.yPix) / 256.0) / 5.0
                    let col = e.baseClass == 0 ? Painter.color(255, 120, 80) : Painter.color(90, 255, 205)
                    p.circleFilled(CGPoint(x: sr.minX + fx * sr.width, y: sr.minY + fy * sr.height), 4.0 * s, col)
                }
            }
        }

        // Velocity bar beside SR scanner
        let velBox = CGRect(x: sr.maxX + 12 * s, y: sr.minY, width: c.maxX - 14 * s - (sr.maxX + 12 * s), height: sr.height)
        p.rectFilled(velBox, Painter.color(6, 10, 20), radius: 6 * s)
        p.rectStroke(velBox, 1.2 * s, Painter.color(65, 110, 175), radius: 6 * s)
        p.text(CGPoint(x: velBox.midX, y: velBox.minY + 6 * s), .centerTop, "VEL", 10 * s, Painter.color(130, 180, 235))
        let velFrac = min(1.0, (CGFloat(sim.velHigh) + CGFloat(sim.velLow) / 256.0) / 4.0)
        let velTrack = CGRect(x: velBox.minX + 12 * s, y: velBox.minY + 24 * s, width: velBox.width - 24 * s, height: velBox.height - 34 * s)
        let fillH = velTrack.height * velFrac
        p.rectFilled(CGRect(x: velTrack.minX, y: velTrack.maxY - fillH, width: velTrack.width, height: fillH), Painter.color(60, 215, 165), radius: 3 * s)

        // 3. Rotation Gauge + Damper Lamps
        let rotBox = CGRect(x: c.minX + 14 * s, y: sr.maxY + 12 * s, width: c.width - 28 * s, height: 50 * s)
        p.rectFilled(rotBox, Painter.color(6, 10, 20), radius: 6 * s)
        p.rectStroke(rotBox, 1.2 * s, Painter.color(65, 110, 175), radius: 6 * s)
        p.text(CGPoint(x: rotBox.minX + 10 * s, y: rotBox.minY + 5 * s), .leftTop, "ROTATION", 10 * s, Painter.color(130, 180, 235))
        p.text(CGPoint(x: rotBox.maxX - 10 * s, y: rotBox.minY + 5 * s), .rightTop,
               "RD:\(sim.rotDamper ? "ON" : "OFF")  VD:\(sim.velDamper ? "ON" : "OFF")",
               10 * s, Painter.color(255, 220, 110))
        let rotTrack = CGRect(x: rotBox.minX + 14 * s, y: rotBox.minY + 26 * s, width: rotBox.width - 28 * s, height: 12 * s)
        p.rectFilled(rotTrack, Painter.color(20, 30, 48), radius: 4 * s)
        p.line(CGPoint(x: rotTrack.midX, y: rotTrack.minY - 3 * s), CGPoint(x: rotTrack.midX, y: rotTrack.maxY + 3 * s), 1.5 * s, Painter.color(150, 185, 225))
        let rotNorm = (CGFloat(Int(sim.rotation) - 0x80) + (CGFloat(sim.rotationFraction) - 128.0) / 256.0) / 5.0
        let knobX = rotTrack.midX + rotNorm * (rotTrack.width * 0.44)
        p.rectFilled(CGRect(x: knobX - 6 * s, y: rotTrack.minY + 1 * s, width: 12 * s, height: rotTrack.height - 2 * s), Painter.color(95, 215, 255), radius: 3 * s)

        // 4. Energy Core (4 bars)
        let engBox = CGRect(x: c.minX + 14 * s, y: rotBox.maxY + 12 * s, width: c.width - 28 * s, height: 142 * s)
        p.rectFilled(engBox, Painter.color(6, 10, 20), radius: 6 * s)
        p.rectStroke(engBox, 1.2 * s, sim.energyLabelInverted ? Painter.color(255, 70, 60) : Painter.color(65, 110, 175), radius: 6 * s)
        let engCol = sim.energyLabelInverted ? Painter.color(255, 85, 75) : Painter.color(140, 210, 255)
        p.text(CGPoint(x: engBox.midX, y: engBox.minY + 8 * s), .centerTop, "ENERGY BANKS", 12 * s, engCol)

        let eDiv16 = sim.energyDiv16
        for bar in 0..<4 {
            let y = engBox.minY + 32 * s + CGFloat(bar) * 26 * s
            p.text(CGPoint(x: engBox.minX + 12 * s, y: y + 1 * s), .leftTop, "\(bar + 1)", 12 * s, Painter.color(160, 185, 220))
            let track = CGRect(x: engBox.minX + 30 * s, y: y, width: engBox.width - 44 * s, height: 16 * s)
            p.rectFilled(track, Painter.color(20, 28, 44), radius: 3 * s)
            let barStart = (3 - bar) * 50
            let frac = CGFloat(max(0, min(50, eDiv16 - barStart))) / 50.0
            if frac > 0 {
                let col: CGColor
                if bar == 3 && eDiv16 < 50 { col = Painter.color(255, 80, 65) }
                else if bar >= 2 { col = Painter.color(245, 195, 65) }
                else { col = Painter.color(65, 230, 155) }
                p.rectFilled(CGRect(x: track.minX, y: track.minY, width: track.width * frac, height: track.height), col, radius: 3 * s)
            }
        }

        // 5. Status / Command / Score Footer
        let statusBox = CGRect(x: c.minX + 14 * s, y: engBox.maxY + 12 * s, width: c.width - 28 * s, height: c.maxY - 14 * s - (engBox.maxY + 12 * s))
        p.rectFilled(statusBox, Painter.color(6, 10, 20), radius: 6 * s)
        p.rectStroke(statusBox, 1.2 * s, Painter.color(65, 110, 175), radius: 6 * s)

        if sim.escapeCapsuleLaunched {
            p.text(CGPoint(x: statusBox.midX, y: statusBox.minY + 12 * s), .centerTop, "ESCAPE CAPSULE", 14 * s, Painter.color(255, 195, 70))
            p.text(CGPoint(x: statusBox.midX, y: statusBox.minY + 32 * s), .centerTop, "LAUNCHED", 14 * s, Painter.color(255, 105, 80))
        } else {
            p.text(CGPoint(x: statusBox.midX, y: statusBox.minY + 10 * s), .centerTop, "SHIELD MODE", 10 * s, Painter.color(125, 170, 220))
            p.text(CGPoint(x: statusBox.midX, y: statusBox.minY + 25 * s), .centerTop, sim.shieldMode.rawValue, 19 * s, Painter.color(95, 225, 255))
        }

        p.line(CGPoint(x: statusBox.minX + 12 * s, y: statusBox.minY + 54 * s), CGPoint(x: statusBox.maxX - 12 * s, y: statusBox.minY + 54 * s), 1 * s, Painter.color(45, 70, 115))
        p.text(CGPoint(x: statusBox.midX, y: statusBox.minY + 62 * s), .centerTop, String(format: "COMMAND %02d", sim.commandNumber), 15 * s, Painter.color(255, 225, 90))
        p.text(CGPoint(x: statusBox.midX, y: statusBox.minY + 88 * s), .centerTop, "RATING", 10 * s, Painter.color(125, 170, 220))
        p.text(CGPoint(x: statusBox.midX, y: statusBox.minY + 104 * s), .centerTop, String(format: "%06d", min(sim.totalScore, 999_999)), 22 * s, Painter.color(110, 245, 165))
    }
}
