import AppKit
import BBCController
import QuartzCore
import StarshipCommandCore

final class GameView: NSView {
    weak var app: AppDelegate?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let app, let ctx = NSGraphicsContext.current?.cgContext else { return }
        app.screen.draw(app.session, in: ctx, size: bounds.size, controllerSession: app.controllerSession)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for t in trackingAreas { removeTrackingArea(t) }
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect, .mouseEnteredAndExited],
            owner: self,
            userInfo: nil
        ))
    }

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command) { super.keyDown(with: event); return }
        app?.input.keyDown(event)
    }

    override func keyUp(with event: NSEvent) { app?.input.keyUp(event.keyCode) }
    override func flagsChanged(with event: NSEvent) { app?.input.flagsChanged(event.modifierFlags) }

    private func point(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }
    override func mouseMoved(with event: NSEvent) { app?.mouseMoved(point(event)) }
    override func mouseDragged(with event: NSEvent) { app?.mouseMoved(point(event)) }
    override func mouseExited(with event: NSEvent) { app?.mouseMoved(CGPoint(x: -1, y: -1)) }
    override func mouseDown(with event: NSEvent) { app?.mouseDown(point(event)) }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: NSWindow!
    var view: GameView!
    let session = Session()
    let screen = Screen()
    let input = Input()
    let audio: Audio
    lazy var controllerSession = BBCControllerSession(monitor: input.controllerMonitor, allowedModes: [.keys, .joystick])

    private var displayLink: CADisplayLink?
    private var lastTime: CFTimeInterval = 0
    private var accumulator = 0.0

    override init() {
        self.audio = Audio(enabled: true)
        super.init()
        audio.enabled = session.soundEnabled
        audio.setHires(session.hiresMode)
        session.controlMode = controllerSession.isJoystickActive ? .joystick : .keys
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        DispatchQueue.global(qos: .userInitiated).async { Art.warm() }
        let size = NSSize(width: 1024, height: 832)
        window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Starship Command"
        window.collectionBehavior = [.fullScreenPrimary]
        window.contentMinSize = NSSize(width: 640, height: 520)
        window.contentAspectRatio = size
        window.backgroundColor = NSColor(srgbRed: 10 / 255, green: 11 / 255, blue: 14 / 255, alpha: 1)
        window.colorSpace = .sRGB
        window.delegate = self
        window.acceptsMouseMovedEvents = true
        window.center()

        view = GameView(frame: NSRect(origin: .zero, size: size))
        view.app = self
        view.autoresizingMask = [.width, .height]
        window.contentView = view
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(view)

        let link = view.displayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationDidResignActive(_ notification: Notification) {
        input.clearAll()
        audio.silence()
    }

    private func buildMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About Starship Command", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Starship Command", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Starship Command", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let gameItem = NSMenuItem()
        main.addItem(gameItem)
        let gameMenu = NSMenu(title: "Game")
        gameMenu.addItem(withTitle: "New Game (F1)", action: #selector(menuNewGame), keyEquivalent: "n")
        gameMenu.addItem(withTitle: "Pause / Resume (F2)", action: #selector(menuPause), keyEquivalent: "p")
        gameMenu.addItem(.separator())
        gameMenu.addItem(withTitle: "Show Records in Finder", action: #selector(menuShowRecords), keyEquivalent: "")
        gameItem.submenu = gameMenu

        let viewItem = NSMenuItem()
        main.addItem(viewItem)
        let viewMenu = NSMenu(title: "View")
        viewMenu.addItem(withTitle: "BBC / Hi-Res Display (F12)", action: #selector(menuDisplay), keyEquivalent: "")
        viewMenu.addItem(withTitle: "Next Phosphor Colour (O)", action: #selector(menuPhosphor), keyEquivalent: "")
        viewMenu.addItem(withTitle: "Toggle Authentic 30.5 Hz / 60 FPS (T)", action: #selector(menuTiming), keyEquivalent: "")
        viewMenu.addItem(.separator())
        viewMenu.addItem(withTitle: "Toggle Large Starship Torpedoes", action: #selector(menuShipTorps), keyEquivalent: "")
        viewMenu.addItem(withTitle: "Toggle Large Enemy Torpedoes", action: #selector(menuEnemyTorps), keyEquivalent: "")
        let fs = viewMenu.addItem(withTitle: "Toggle Full Screen", action: #selector(menuFullScreen), keyEquivalent: "f")
        fs.keyEquivalentModifierMask = [.command, .control]
        viewItem.submenu = viewMenu
        NSApp.mainMenu = main
    }

    @objc func menuNewGame() { handleFKey(1) }
    @objc func menuPause() { handleFKey(2) }
    @objc func menuDisplay() { handleFKey(12) }
    @objc func menuPhosphor() { session.cyclePhosphor() }
    @objc func menuTiming() { session.toggleTiming() }
    @objc func menuShipTorps() { session.setStarshipLargeTorpedoes(!session.sim.starshipLargeTorpedoes) }
    @objc func menuEnemyTorps() { session.setEnemyLargeTorpedoes(!session.sim.enemyLargeTorpedoes) }
    @objc func menuFullScreen() { window.toggleFullScreen(nil) }
    @objc func menuShowRecords() {
        let url = StarFleetRecords.defaultURL()
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: url.path) {
            session.records.save(to: url)
        }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private func flyWith(_ mode: BBCControlMode) {
        controllerSession.selectMode(mode)
        session.controlMode = controllerSession.isJoystickActive ? .joystick : .keys
    }

    private func handleFKey(_ f: Int) {
        if f == 8 {
            controllerSession.cycleMode()
            session.controlMode = controllerSession.isJoystickActive ? .joystick : .keys
            return
        }
        if f == 1 || f == 2 || f == 11 {
            controllerSession.clearPauseBanner()
        }
        if session.functionKey(f) {
            window.toggleFullScreen(nil)
        }
        audio.enabled = session.soundEnabled
        audio.setHires(session.hiresMode)
    }

    // MARK: - Mouse

    private var strip: CGRect { Screen.layout(view.bounds.size, showStrip: session.showKeyStrip).strip }

    func mouseMoved(_ p: CGPoint) {
        let h = session.showKeyStrip ? KeyStrip.button(at: p, strip: strip) : nil
        if h != screen.hover { screen.hover = h; view.needsDisplay = true }
    }

    func mouseDown(_ p: CGPoint) {
        guard session.showKeyStrip, let i = KeyStrip.button(at: p, strip: strip) else { return }
        handleFKey(i + 1)
        view.needsDisplay = true
    }

    // MARK: - Frame Loop

    @objc func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        let dt = lastTime == 0 ? 0 : min(now - lastTime, 0.25)
        lastTime = now
        accumulator += dt
        let period = 1.0 / session.framesPerSecond
        var stepped = false
        var steps = 0
        while accumulator >= period && steps < 4 {
            accumulator -= period
            steps += 1
            step(period)
            stepped = true
        }
        if steps == 4 { accumulator = 0 }
        if stepped { view.needsDisplay = true }
    }

    private func step(_ dt: Double) {
        audio.updateCooldowns(dt)
        audio.enabled = session.soundEnabled
        let ctrlTick = controllerSession.tick(
            dt: dt,
            isPlaying: session.screen == .playing && !session.paused && session.overlay == .none,
            isPaused: session.paused,
            allowBatteryPopup: session.screen != .nameEntry
        )
        if ctrlTick.shouldAutoPause {
            session.paused = true
            session.controlMode = .keys
        }
        if ctrlTick.didReconnect {
            session.controlMode = .joystick
        }

        // The controller away from combat. Picking it up to start or go on chooses it, whatever F8 says.
        let pad = input.padPresses(dt: dt)
        session.padNames = input.padNames
        let inCombat = session.screen == .playing && session.overlay == .none && !session.paused
        if !inCombat, !controllerSession.isJoystickActive, pad.contains(.confirm) || pad.contains(.start) {
            flyWith(.joystick)
        }
        if controllerSession.isJoystickActive {
            for press in pad where session.pad(press) {
                input.waitForFireRelease()
                if !session.paused { controllerSession.clearPauseBanner() }
            }
        }
        input.useController = session.controlMode == .joystick

        let presses = input.takePressed()
        let typed = input.takeTypedChars()

        // Name entry captures alphanumeric typing before game hotkeys
        if session.screen == .nameEntry && session.overlay == .none {
            for k in presses {
                if k == Input.K.ret || k == Input.K.enter { _ = session.continueKey(); return }
                if k == Input.K.delete { session.backspaceNameEntry(); return }
                if k == Input.K.escape { session.escape(); return }
                if let f = Input.K.fKeys[k] { handleFKey(f); return }
            }
            for ch in typed {
                session.handleNameEntryCharacter(ch)
            }
            return
        }

        var continued = false
        for k in presses {
            if k == Input.K.escape {
                if session.paused { controllerSession.clearPauseBanner() }
                session.escape()
                continue
            }
            if let f = Input.K.fKeys[k] { handleFKey(f); continue }
            if k == Input.K.o { session.cyclePhosphor(); continue }
            if k == Input.K.t { session.toggleTiming(); continue }
            if k == Input.K.p && session.screen == .playing && session.overlay == .none {
                session.paused.toggle()
                if !session.paused { controllerSession.clearPauseBanner() }
                continue
            }
            if session.screen == .combatPrep && session.overlay == .none, let digit = Input.K.prepDigits[k] {
                if digit >= 8 { flyWith(digit == 9 ? .joystick : .keys) } else { session.prepKey(digit) }
                continue
            }
            if k == Input.K.ret || k == Input.K.enter || k == Input.K.space {
                if session.continueKey() { continued = true }
            }
        }

        var controls = input.poll(keyPresses: presses, rotDamperNow: session.sim.rotDamper, velDamperNow: session.sim.velDamper)
        if continued { controls.fire = false }

        session.step(controls, dt: dt)

        for ev in session.drainEvents() {
            switch ev {
            case .starshipTorpedo: audio.play("starshipTorpedo")
            case .enemyTorpedo: audio.play("enemyTorpedo")
            case .enemyHit: audio.play("enemyHit")
            case .starshipHit: audio.play("starshipHit")
            case .enemyExploded: audio.play("enemyExploded")
            case .enemyCollision: audio.play("enemyCollision")
            case .lowEnergyBeep: audio.playLowEnergy()
            case .escapeCapsuleBeep: audio.playEscapeBeep()
            case .starshipExplosionStep(let vol, _):
                if session.sim.starshipExplosionCountdown == StarshipSim.starshipExplosionDuration - 1 || vol == 15 {
                    audio.play("starshipExploded")
                }
            case .engine(let band): audio.setEngine(band: band)
            case .engineStop: audio.stopEngine()
            case .hiresChanged(let on): audio.setHires(on)
            case .rumble(let lo, let hi, let ms): input.rumble(low: lo, high: hi, ms: ms)
            }
        }
        if session.paused || session.screen != .playing || session.overlay != .none {
            audio.silence()
        }
    }
}

// MARK: - Entry

let args = CommandLine.arguments
if args.contains("--trace") {
    FileHandle.standardOutput.write(Trace.run().data(using: .utf8)!)
    exit(0)
}
if let i = args.firstIndex(of: "--icon"), i + 1 < args.count {
    IconRenderer.write(to: args[i + 1])
    exit(0)
}
if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
    Snapshot.run(outputDirectory: args[i + 1])
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
