import AppleShims
import BBCController
import StarshipCommandCore

/// What the Mac's AppDelegate keeps between frames. The rest of it, from main.swift, is the class AppDelegate made from this one.
class Player {
    let session = Session()
    let screen = Screen()
    let input = Input()
    let audio = Audio(enabled: true)
    lazy var controllerSession = BBCControllerSession(monitor: input.controllerMonitor, allowedModes: [.keys, .joystick])
    var lastTime = 0.0
    var accumulator = 0.0
    var size = CGSize(width: 1024, height: 832)

    init() {
        audio.enabled = session.soundEnabled
        audio.setHires(session.hiresMode)
        session.controlMode = controllerSession.isJoystickActive ? .joystick : .keys
        Art.warm()
    }
}

func makeGame() -> PaintedGame { AppDelegate() }

/// What the Mac's GameView does.
extension AppDelegate: PaintedGame {
    func drawFrame(_ ctx: CGContext, _ size: CGSize) {
        self.size = size
        tick(WebClock.now)
        screen.draw(session, in: ctx, size: size, controllerSession: controllerSession)
    }

    /// Shift with 7 or 8 is not a function key, whatever the page takes it for, when a name is being typed.
    func keyDown(_ k: WebKey) { input.keyDown(k) }
    func keyUp(_ k: WebKey) { input.keyUp(k.keyCode) }
    func modifiers(shift: Bool, control: Bool) { input.flagsChanged(shift ? .shift : []) }

    func mouse(_ kind: Int32, _ button: Int, _ p: CGPoint) {
        mouseMoved(kind == 3 ? CGPoint(x: -1, y: -1) : p)
        if kind == 1, button == 0 { mouseDown(p) }
    }

    /// Pauses too, which the Mac game doesn't: a browser stops drawing a page that is out of sight.
    func leave() {
        input.clearAll()
        audio.silence()
        if session.screen == .playing { session.paused = true }
    }
    func fullscreen(_ on: Bool) {}

    /// The game has uses of its own for the digits, everywhere but on the title and the pages over it.
    var numberKeysInPlay: Int { session.overlay == .none && session.screen != .frontiersTitle ? 10 : 0 }

    /// 3 is the attackers left, 8 how fast the ship goes, 9 the energy, 10 whether the shields are up, 11 the torpedoes in flight.
    func testState(_ which: Int32) -> Double {
        let sim = session.sim
        switch which {
        case 0: return Double(sim.totalScore)
        case 1: return sim.starshipHasExploded ? 0 : 1
        case 2: return Double(sim.commandNumber)
        case 3: return Double(sim.enemies.count { !$0.isExploding })
        case 4:
            switch session.screen {
            case .frontiersTitle: return 0
            case .nameEntry: return 2
            default: return 1
            }
        case 5: return session.hiresMode ? 0 : 2
        case 6: return session.paused ? 1 : 0
        case 7: return Double(sim.rotation)
        case 8: return Double(sim.velHigh) + Double(sim.velLow) / 256
        case 9: return Double(sim.energy)
        case 10: return sim.shieldsActive ? 1 : 0
        case 11: return Double(sim.starshipTorpedoes.count { $0.active })
        case 12: return session.overlay == .none ? 0 : 1
        case 13: return session.screen == .debriefing ? 1 : 0
        case 14: return session.screen == .combatPrep ? 1 : 0
        default: return sim.escapeCapsuleLaunched ? 1 : 0
        }
    }

    /// 0 starts a new game, 1 sets the score, 2 ends the command, 3 goes to the title.
    func testSet(_ which: Int32, _ value: Int) {
        switch which {
        case 0:
            session.overlay = .none
            session.screen = .combatPrep
            _ = session.continueKey()
        case 1: session.sim.totalScore = value
        case 2: session.sim.energy = 0
        default:
            session.overlay = .none
            session.paused = false
            session.screen = .frontiersTitle
        }
    }
}

// MARK: The Mac's proofs, run in the browser

/// Draws the n-th of the pictures that the Mac's --snapshot saves, counting from 1, and says how many there are.
@_expose(wasm, "test_picture") @_cdecl("test_picture")
public func testPicture(_ n: Int32) -> Int32 {
    var i: Int32 = 0
    let screen = Screen()
    Snapshot.run { session, _ in
        i += 1
        guard i == n else { return }
        canvas.begin(scaleX: 1, scaleY: 1)
        screen.draw(session, in: canvas, size: CGSize(width: 1024, height: 832))
        canvas.show()
    }
    return i
}

/// Leaves what the Mac's --trace prints in the inbox.
@_expose(wasm, "test_trace") @_cdecl("test_trace")
public func testTrace() -> Int32 {
    let text = Array(Trace.run().utf8)
    text.withUnsafeBytes { inbox.copyMemory(from: $0.baseAddress!, byteCount: $0.count) }
    return Int32(text.count)
}
