import AppKit
import BBCController
import BBCFrame
import StarshipCommandCore

/// Draws one whole frame into a window-sized flipped context: the letterboxed 1024x768 game
/// picture (BBC Mode 4 or Hi-Res) and the 64-pt clickable BBC function-key strip.
final class Screen {
    static let logicalW: CGFloat = 1024, pictureH: CGFloat = 768, stripH: CGFloat = 64

    var hover: Int? = nil
    private let bbc = BBCRenderer()

    struct Layout {
        var game: CGRect
        var strip: CGRect
        var scale: CGFloat
    }

    static func layout(_ size: CGSize, showStrip: Bool) -> Layout {
        let sh = showStrip ? stripH : 0
        let lh = pictureH + sh
        let s = max(min(size.width / logicalW, size.height / lh), 0.1)
        let tw = logicalW * s, th = lh * s
        let ox = (size.width - tw) / 2, oy = (size.height - th) / 2
        return Layout(
            game: CGRect(x: ox, y: oy, width: logicalW * s, height: pictureH * s),
            strip: CGRect(x: ox, y: oy + pictureH * s, width: logicalW * s, height: sh * s),
            scale: s
        )
    }

    func draw(_ session: Session, in ctx: CGContext, size: CGSize, controllerSession: BBCControllerSession? = nil) {
        let p = Painter(ctx: ctx)
        p.rectFilled(CGRect(origin: .zero, size: size), Painter.color(10, 11, 14))
        let l = Screen.layout(size, showStrip: session.showKeyStrip)

        ctx.saveGState()
        ctx.clip(to: l.game)
        if session.hiresMode, session.screen == .frontiersTitle, session.overlay == .none {
            let soft = TitleBackdrop.picture { HiResView.draw(Painter(ctx: $0), rect: CGRect(x: 0, y: 0, width: 1024, height: 768), scale: 1, session: session) }
            if let soft { p.image(soft, in: l.game, smooth: true) }
        } else if session.hiresMode {
            HiResView.draw(p, rect: l.game, scale: l.scale, session: session)
        } else {
            bbc.render(session)
            if let img = bbcImage(session) {
                p.image(img, in: l.game)
            }
        }
        if session.screen == .frontiersTitle, session.overlay == .none { drawTitle(p, l.game, session) }
        if let cs = controllerSession {
            let s = max(l.scale, 0.35)
            if cs.showLowBatteryBanner {
                let text = "CONTROLLER BATTERY LOW: \(cs.lowBatteryToastPercent)%"
                let bw = min(l.game.width - 40 * s, CGFloat(text.count) * 9.5 * s + 40 * s)
                let rect = CGRect(x: l.game.midX - bw / 2, y: l.game.minY + 14 * s, width: bw, height: 30 * s)
                p.rectFilled(rect, Painter.color(56, 22, 8, 0.92), radius: 6 * s)
                _ = p.text(CGPoint(x: rect.midX, y: rect.midY), .centerCenter, text, 13 * s, Painter.color(255, 200, 68), regular: false)
            }
            if session.paused && session.overlay == .none {
                let statusLine = "F8: \(cs.statusText(showNoController: false))"
                let bannerLine: String
                let bannerCol: CGColor
                switch cs.pauseBanner {
                case .disconnected:
                    bannerLine = "CONTROLLER DISCONNECTED - RECONNECT OR USE KEYS"
                    bannerCol = Painter.color(255, 110, 72)
                case .reconnected:
                    bannerLine = "CONTROLLER RECONNECTED - PRESS \(session.padNames?.confirm ?? "F1"), F2 OR P TO RESUME"
                    bannerCol = Painter.color(115, 245, 112)
                case .none:
                    bannerLine = ""
                    bannerCol = Painter.color(255, 255, 255)
                }
                let bw = min(l.game.width - 40 * s, max(320 * s, CGFloat(max(bannerLine.count, statusLine.count)) * 8.6 * s + 36 * s))
                let bh: CGFloat = bannerLine.isEmpty ? 30 * s : 52 * s
                let rect = CGRect(x: l.game.midX - bw / 2, y: l.game.midY + 90 * s, width: bw, height: bh)
                p.rectFilled(rect, Painter.color(12, 16, 24, 0.90), radius: 6 * s)
                if !bannerLine.isEmpty {
                    _ = p.text(CGPoint(x: rect.midX, y: rect.minY + 15 * s), .centerCenter, bannerLine, 12 * s, bannerCol, regular: false)
                }
                _ = p.text(CGPoint(x: rect.midX, y: rect.maxY - 14 * s), .centerCenter, statusLine, 12.5 * s, Painter.color(120, 215, 255), regular: false)
            } else if session.overlay == .controls {
                let statusLine = "F8: \(cs.statusText(showNoController: true))"
                let bw = min(l.game.width - 40 * s, max(260 * s, CGFloat(statusLine.count) * 8.6 * s + 32 * s))
                let rect = CGRect(x: l.game.midX - bw / 2, y: l.game.maxY - 40 * s, width: bw, height: 28 * s)
                p.rectFilled(rect, Painter.color(12, 16, 24, 0.90), radius: 6 * s)
                _ = p.text(CGPoint(x: rect.midX, y: rect.midY), .centerCenter, statusLine, 12.5 * s, Painter.color(255, 218, 108), regular: false)
            }
        }
        ctx.restoreGState()

        if session.showKeyStrip {
            KeyStrip.draw(p, l.strip, l.scale, session, hover: hover, controllerSession: controllerSession)
        }
    }

    private static let logo: CGImage? = {
        func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: 1) }
        return TitleLogo.image("STARSHIP COMMAND", width: 1720, height: 250, style: TitleLogo.Style(
            fade: [(0, c(0.96, 1, 1)), (0.45, c(0.62, 0.85, 1)), (0.56, c(0.2, 0.5, 0.92)), (1, c(0.08, 0.16, 0.5))],
            glow: c(0.3, 0.65, 1)))
    }()

    /// The standard title page over the planet and the ship: white alone in the BBC's two-colour picture.
    private func drawTitle(_ p: Painter, _ g: CGRect, _ session: Session) {
        let ink = session.phosphor.tint(0xF5F5F5)
        let phosphor = bbcLinearColor(Float(ink >> 16 & 0xFF) / 255, Float(ink >> 8 & 0xFF) / 255, Float(ink & 0xFF) / 255)
        let pad = session.padNames
        let best = session.records.entries.prefix(3).map { TitlePage.Row(String($0.name.prefix(14)), String($0.score)) }
        let page = TitlePage(
            title: "STARSHIP COMMAND", titleRows: Array(repeating: BBCTitle.white, count: 8),
            credit: "ACORNSOFT 1983   ·   2022 EDITION BY TOBYLOBSTER",
            tagline: "DEFEND THE FRONTIERS OF SPACE",
            prompt: pad.map { "PRESS \($0.confirm), SPACE OR F1 TO PLAY" } ?? "PRESS SPACE OR F1 TO PLAY",
            rows: best + Array(repeating: .init("---", "0"), count: 3 - best.count),
            hint: "\(pad.map { "\($0.back) OR " } ?? "")RETURN COMBAT PREPARATION   ·   F5 HIGH SCORES   ·   F6 KEY LIST")
        PagePainter.draw(in: p.ctx, picture: g, flipped: true, hires: session.hiresMode, phosphor: session.hiresMode ? nil : phosphor) {
            $0.draw(page, logo: Screen.logo, bright: session.renderTime.truncatingRemainder(dividingBy: 1) < 0.5,
                    dim: TitleBackdrop.fade * 0.7)   // space is dark already
        }
    }

    private func bbcImage(_ session: Session) -> CGImage? {
        let px = bbc.present(scanlines: session.scanlines, phosphor: session.phosphor)
        let data = px.withUnsafeBufferPointer { Data(buffer: $0) } as CFData
        guard let provider = CGDataProvider(data: data) else { return nil }
        let info = CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue)
        return CGImage(
            width: BBCRenderer.outWidth,
            height: BBCRenderer.outHeight,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: BBCRenderer.outWidth * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: info,
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
}

/// The clickable 12-key BBC function-key strip under the screen.
enum KeyStrip {
    static let buttons = 12

    struct KeySpec {
        let fk: String
        let shortcut: String
        let title: String
        let setting: String
        let isOn: Bool
        let isDimmed: Bool
    }

    static func buttonRect(_ strip: CGRect, _ i: Int) -> CGRect {
        let s = strip.width / 1024
        let margin = 8 * s, gap = 4 * s
        let bw = (strip.width - 2 * margin - gap * CGFloat(buttons - 1)) / CGFloat(buttons)
        return CGRect(
            x: strip.minX + margin + CGFloat(i) * (bw + gap),
            y: strip.minY + 6 * s,
            width: bw,
            height: strip.height - 12 * s
        )
    }

    static func button(at pt: CGPoint, strip: CGRect) -> Int? {
        guard strip.contains(pt) else { return nil }
        return (0..<buttons).first { buttonRect(strip, $0).contains(pt) }
    }

    static func specs(_ session: Session, controllerSession: BBCControllerSession? = nil) -> [KeySpec] {
        let sim = session.sim
        let inCombat = session.screen == .playing && session.overlay == .none

        let f1Title: String
        let f1State: String
        let f1Blue: Bool
        if inCombat && session.paused {
            f1Title = "Resume"; f1State = "Paused"; f1Blue = false
        } else if inCombat {
            f1Title = "Playing"; f1State = String(format: "Cmd %02d", sim.commandNumber); f1Blue = true
        } else {
            f1Title = "Play"; f1State = session.screen == .combatPrep ? "Launch" : "Start"; f1Blue = false
        }

        let gfx: String
        if session.hiresMode { gfx = "Hi-Res" }
        else if session.phosphor == .green { gfx = "BBC Green" }
        else if session.phosphor == .amber { gfx = "BBC Amber" }
        else { gfx = "BBC Mode" }

        return [
            KeySpec(fk: "F1", shortcut: session.screen == .frontiersTitle && session.overlay == .none ? "SPC" : "RET", title: f1Title, setting: f1State, isOn: f1Blue, isDimmed: false),
            KeySpec(fk: "F2", shortcut: "P", title: "Pause", setting: session.paused ? "ON" : "OFF", isOn: session.paused, isDimmed: !inCombat),
            KeySpec(fk: "F3", shortcut: "", title: "Sound", setting: session.soundEnabled ? "ON" : "OFF", isOn: session.soundEnabled, isDimmed: false),
            KeySpec(fk: "F4", shortcut: "B/V", title: "Shields", setting: sim.shieldMode.rawValue, isOn: inCombat && sim.shieldsActive, isDimmed: !inCombat),
            KeySpec(fk: "F5", shortcut: "", title: "Hi-Scores", setting: "Fleet", isOn: session.overlay == .records, isDimmed: false),
            // F6 shows which keys do what; F8 chooses what you fly with
            KeySpec(fk: "F6", shortcut: "", title: "Help", setting: "Key List", isOn: session.overlay == .controls, isDimmed: false),
            KeySpec(fk: "F7", shortcut: "1/2", title: "Rot Damp", setting: sim.rotDamper ? "ON" : "OFF", isOn: sim.rotDamper, isDimmed: false),
            KeySpec(
                fk: "F8", shortcut: "", title: "Fly With",
                setting: session.controlMode == .joystick ? "Joystick" : "Keyboard",
                isOn: session.controlMode == .joystick,
                isDimmed: controllerSession?.canToggleF8 == false
            ),
            KeySpec(fk: "F9", shortcut: "3/4", title: "Vel Damp", setting: sim.velDamper ? "ON" : "OFF", isOn: sim.velDamper, isDimmed: false),
            KeySpec(fk: "F10", shortcut: "", title: "Full Scrn", setting: "Window", isOn: false, isDimmed: false),
            KeySpec(fk: "F11", shortcut: "ESC", title: "Title", setting: "Screen", isOn: false, isDimmed: session.overlay == .none && (session.screen == .frontiersTitle || session.screen == .nameEntry)),
            KeySpec(fk: "F12", shortcut: "", title: "Display", setting: gfx, isOn: session.hiresMode, isDimmed: false)
        ]
    }

    static func draw(_ p: Painter, _ strip: CGRect, _ scale: CGFloat, _ session: Session, hover: Int?, controllerSession: BBCControllerSession? = nil) {
        let s = max(strip.width / 1024, 0.25)
        p.rectFilled(strip, Painter.color(28, 26, 24))
        p.line(CGPoint(x: strip.minX, y: strip.minY), CGPoint(x: strip.maxX, y: strip.minY), max(2 * s, 1), Painter.color(110, 98, 82))

        for (i, k) in specs(session, controllerSession: controllerSession).enumerated() {
            let r = buttonRect(strip, i)
            let hovered = hover == i && !k.isDimmed
            let base: CGColor, top: CGColor, bottom: CGColor
            if k.isDimmed {
                base = Painter.color(72, 34, 30)
                top = Painter.color(92, 46, 40)
                bottom = Painter.color(42, 18, 16)
            } else if k.isOn {
                base = hovered ? Painter.color(64, 158, 228) : Painter.color(44, 132, 200)
                top = Painter.color(110, 195, 255)
                bottom = Painter.color(20, 68, 115)
            } else {
                base = hovered ? Painter.color(218, 52, 34) : Painter.color(186, 36, 22)
                top = hovered ? Painter.color(248, 108, 86) : Painter.color(225, 76, 56)
                bottom = Painter.color(112, 16, 10)
            }

            let bevel = max(2 * s, 1)
            p.rectFilled(r.insetBy(dx: -s, dy: -s), Painter.color(12, 10, 10), radius: 4 * s)
            p.rectFilled(r, base, radius: 4 * s)
            p.line(CGPoint(x: r.minX + 2 * s, y: r.minY + s), CGPoint(x: r.maxX - 2 * s, y: r.minY + s), bevel, top)
            p.line(CGPoint(x: r.minX + 2 * s, y: r.maxY - 2 * s), CGPoint(x: r.maxX - 2 * s, y: r.maxY - 2 * s), bevel, bottom)

            let alpha: CGFloat = k.isDimmed ? 0.50 : 1.0
            let label = k.shortcut.isEmpty ? k.fk : "\(k.fk)/\(k.shortcut)"
            p.text(CGPoint(x: r.midX, y: r.minY + 4 * s), .centerTop, label, 11 * s, Painter.color(255, 240, 185, alpha), regular: true)
            p.text(CGPoint(x: r.midX, y: r.minY + 19 * s), .centerTop, k.title.uppercased(), 10 * s, Painter.color(255, 255, 255, alpha), regular: true)
            p.text(CGPoint(x: r.midX, y: r.minY + 33 * s), .centerTop, k.setting.uppercased(), 10 * s, Painter.color(255, 228, 110, alpha), regular: true)
        }
    }
}
