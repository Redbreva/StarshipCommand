import AppKit
import BBCController
import CoreHaptics
import GameController
import StarshipCommandCore

/// Keyboard and Xbox / PlayStation controller input with CoreHaptics rumble.
final class Input {
    enum K {
        static let z: UInt16 = 6, x: UInt16 = 7, m: UInt16 = 46, n: UInt16 = 45
        static let comma: UInt16 = 43, slash: UInt16 = 44, semicolon: UInt16 = 41
        static let f: UInt16 = 3, g: UInt16 = 5, b: UInt16 = 11, v: UInt16 = 9, c: UInt16 = 8
        static let p: UInt16 = 35, o: UInt16 = 31, t: UInt16 = 17
        static let k1: UInt16 = 18, k2: UInt16 = 19, k3: UInt16 = 20, k4: UInt16 = 21
        static let k5: UInt16 = 23, k6: UInt16 = 22, k7: UInt16 = 26, k8: UInt16 = 28, k9: UInt16 = 25, k0: UInt16 = 29
        static let space: UInt16 = 49, ret: UInt16 = 36, enter: UInt16 = 76, escape: UInt16 = 53, delete: UInt16 = 51
        static let left: UInt16 = 123, right: UInt16 = 124, down: UInt16 = 125, up: UInt16 = 126
        static let fKeys: [UInt16: Int] = [122: 1, 120: 2, 99: 3, 118: 4, 96: 5, 97: 6, 98: 7, 100: 8, 101: 9, 109: 10, 103: 11, 111: 12]
        static let prepDigits: [UInt16: Int] = [k0: 0, k1: 1, k2: 2, k3: 3, k4: 4, k5: 5, k6: 6, k7: 7, k8: 8, k9: 9]
    }

    private var down = Set<UInt16>()
    private var pressed: [UInt16] = []
    private var typedChars: [Character] = []
    private(set) var shift = false
    var useController = false

    let controllerMonitor = BBCControllerMonitor()
    var hasController: Bool { controllerMonitor.hasController }
    var controllerBattery: BBCControllerBattery? { controllerMonitor.battery }

    private var prevButtons: UInt32 = 0
    private var discoveryStarted = false
    private var hapticEngine: CHHapticEngine?
    private weak var hapticController: GCController?

    func keyDown(_ event: NSEvent) {
        let code = event.keyCode
        if !event.isARepeat {
            pressed.append(code)
            down.insert(code)
        }
        if let chars = event.characters {
            for ch in chars { typedChars.append(ch) }
        }
    }

    func keyUp(_ code: UInt16) { down.remove(code) }
    func flagsChanged(_ flags: NSEvent.ModifierFlags) { shift = flags.contains(.shift) }

    func clearAll() {
        down.removeAll()
        pressed.removeAll()
        typedChars.removeAll()
        shift = false
    }

    func takePressed() -> [UInt16] {
        defer { pressed.removeAll() }
        return pressed
    }

    func takeTypedChars() -> [Character] {
        defer { typedChars.removeAll() }
        return typedChars
    }

    private func isDown(_ codes: UInt16...) -> Bool { codes.contains { down.contains($0) } }

    // MARK: - Controller

    private func currentController() -> GCController? {
        controllerMonitor.refreshController()
        return controllerMonitor.controller
    }

    var padNames: PadNames? {
        guard let gp = currentController()?.extendedGamepad else { return nil }
        return gp is GCDualSenseGamepad || gp is GCDualShockGamepad ? .playStation : .xbox
    }

    private var padHeld: [PadPress: Double] = [:]
    private var holdingFire = false

    /// The controller's new presses, for the title, the menus and pausing. Up and down repeat while held.
    func padPresses(dt: Double) -> [PadPress] { padPresses(currentController()?.extendedGamepad, dt: dt) }

    func padPresses(_ pad: GCExtendedGamepad?, dt: Double) -> [PadPress] {
        guard let gp = pad else { padHeld.removeAll(); return [] }
        let x = gp.leftThumbstick.xAxis.value, y = gp.leftThumbstick.yAxis.value
        let now: [(PadPress, Bool)] = [
            (.confirm, gp.buttonA.isPressed), (.start, gp.buttonMenu.isPressed || gp.buttonOptions?.isPressed == true),
            (.back, gp.buttonB.isPressed), (.help, gp.buttonX.isPressed), (.scores, gp.buttonY.isPressed),
            (.up, gp.dpad.up.isPressed || y > 0.6), (.down, gp.dpad.down.isPressed || y < -0.6),
            (.left, gp.dpad.left.isPressed || x < -0.6), (.right, gp.dpad.right.isPressed || x > 0.6)
        ]
        var out: [PadPress] = []
        for (press, on) in now {
            guard on else { padHeld[press] = nil; continue }
            if let held = padHeld[press] {
                var t = held + dt
                if t >= 0.45, press == .up || press == .down { out.append(press); t -= 0.10 }
                padHeld[press] = t
            } else {
                out.append(press)
                padHeld[press] = 0
            }
        }
        return out
    }

    /// The button or key that began or resumed the game has to be let go before it fires
    func waitForFireRelease() {
        holdingFire = true
        down.subtract([K.space, K.ret, K.enter])
    }

    func poll(keyPresses: [UInt16], rotDamperNow: Bool, velDamperNow: Bool) -> GameControls {
        var c = GameControls()

        // Keyboard
        if isDown(K.z, K.left) { c.rotate -= 1 }
        if isDown(K.x, K.right) { c.rotate += 1 }
        if isDown(K.m, K.semicolon, K.up) { c.thrust += 1 }
        if isDown(K.comma, K.slash, K.down) { c.thrust -= 1 }
        if isDown(K.ret, K.enter, K.n, K.space) { c.fire = true }

        for k in keyPresses {
            if k == K.f { c.launchPort = true }
            if k == K.g { c.launchStarboard = true }
            if k == K.b { c.shieldsOn = true }
            if k == K.v { c.shieldsOff = true }
            if k == K.c { c.shieldsAuto = true }
            if k == K.k1 { c.rotDamperOn = true }
            if k == K.k2 { c.rotDamperOn = false }
            if k == K.k3 { c.velDamperOn = true }
            if k == K.k4 { c.velDamperOn = false }
        }

        // Controller (when F8 = JOY)
        if useController, let gc = currentController(), let gp = gc.extendedGamepad {
            let lx = gp.leftThumbstick.xAxis.value
            let ly = gp.leftThumbstick.yAxis.value
            if lx < -0.25 || gp.dpad.left.isPressed { c.rotate = -1 }
            else if lx > 0.25 || gp.dpad.right.isPressed { c.rotate = 1 }

            if gp.rightTrigger.value > 0.25 || ly > 0.25 || gp.dpad.up.isPressed { c.thrust = 1 }
            else if gp.leftTrigger.value > 0.25 || ly < -0.25 || gp.dpad.down.isPressed { c.thrust = -1 }

            let trigger = gp.rightShoulder.isPressed || gp.buttonA.isPressed
            if !trigger { holdingFire = false }
            if trigger && !holdingFire { c.fire = true }

            var btnMask: UInt32 = 0
            func bit(_ on: Bool?, _ i: Int) { if on == true { btnMask |= (1 << UInt32(i)) } }
            bit(gp.buttonX.isPressed, 0)
            bit(gp.buttonB.isPressed, 1)
            bit(gp.buttonY.isPressed, 2)
            bit(gp.leftThumbstickButton?.isPressed, 3)
            bit(gp.rightThumbstickButton?.isPressed, 4)

            let edges = btnMask & ~prevButtons
            prevButtons = btnMask
            if (edges & (1 << 0)) != 0 { c.rotDamperOn = !rotDamperNow }
            if (edges & (1 << 1)) != 0 { c.velDamperOn = !velDamperNow }
            if (edges & (1 << 2)) != 0 { c.shieldsAuto = true }
            if gp.leftShoulder.isPressed {
                if (edges & (1 << 3)) != 0 { c.launchPort = true }
                if (edges & (1 << 4)) != 0 { c.launchStarboard = true }
            }
        } else {
            prevButtons = 0
        }

        return c
    }

    func rumble(low: Float, high: Float, ms: Int) {
        guard useController, let gc = currentController(), let haptics = gc.haptics else { return }
        if hapticController !== gc || hapticEngine == nil {
            hapticController = gc
            hapticEngine = haptics.createEngine(withLocality: .default)
            try? hapticEngine?.start()
        }
        guard let engine = hapticEngine else { return }
        let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: min(max(low, 0), 1))
        let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: min(max(high, 0), 1))
        let ev = CHHapticEvent(eventType: .hapticContinuous, parameters: [intensity, sharpness], relativeTime: 0, duration: Double(ms) / 1000.0)
        if let pattern = try? CHHapticPattern(events: [ev], parameters: []),
           let player = try? engine.makePlayer(with: pattern) {
            try? player.start(atTime: 0)
        }
    }
}
