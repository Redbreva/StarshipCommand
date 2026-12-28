// Top-level game session state machine, preferences, function-key actions,
// Frontiers spinning globe state, and audio/rumble event queue.

import Foundation

public enum Phosphor: String, CaseIterable, Sendable {
    case classic = "CLASSIC"
    case green = "GREEN"
    case amber = "AMBER"

    public var next: Phosphor {
        let all = Phosphor.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    public func tint(_ rgb: UInt32) -> UInt32 {
        switch self {
        case .classic:
            return rgb
        case .green, .amber:
            let r = Double((rgb >> 16) & 0xFF)
            let g = Double((rgb >> 8) & 0xFF)
            let b = Double(rgb & 0xFF)
            let lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
            func byte(_ v: Double) -> UInt32 { UInt32(min(max(Int(v.rounded(.towardZero)), 0), 255)) }
            if self == .green {
                return (byte(lum * 45) << 16) | (byte(lum * 255) << 8) | byte(lum * 70)
            }
            return (byte(lum * 255) << 16) | (byte(lum * 185) << 8) | byte(lum * 45)
        }
    }
}

public enum ControlMode: String, CaseIterable, Sendable {
    case keys = "KEYS"
    case joystick = "JOY"

    public var next: ControlMode {
        self == .keys ? .joystick : .keys
    }
}

public enum GameScreen: String, Sendable {
    case frontiersTitle
    case combatPrep
    case playing
    case debriefing
    case nameEntry
}

public enum OverlayPage: String, Sendable {
    case none
    case records
    case controls
}

public enum GameEvent: Equatable, Sendable {
    case starshipTorpedo
    case enemyTorpedo
    case enemyHit
    case starshipHit
    case enemyExploded
    case enemyCollision
    case lowEnergyBeep
    case escapeCapsuleBeep(countdown: Int)
    case starshipExplosionStep(volume: Int, pitch: Int)
    case engine(band: Int)
    case engineStop
    case hiresChanged(Bool)
    case rumble(low: Float, high: Float, ms: Int)
}

public struct GameControls: Sendable {
    public var rotate: Int = 0
    public var thrust: Int = 0
    public var fire: Bool = false
    public var launchPort: Bool = false
    public var launchStarboard: Bool = false
    public var shieldsOn: Bool = false
    public var shieldsOff: Bool = false
    public var shieldsAuto: Bool = false
    public var rotDamperOn: Bool? = nil
    public var velDamperOn: Bool? = nil

    public init() {}
}

/// A press on a controller, by what it does away from combat
public enum PadPress: Sendable { case confirm, start, back, help, scores, up, down, left, right }

/// What the connected controller calls its buttons
public struct PadNames: Sendable, Equatable {
    public let confirm: String, start: String, back: String, help: String, scores: String
    public static let xbox = PadNames(confirm: "A", start: "MENU", back: "B", help: "X", scores: "Y")
    public static let playStation = PadNames(confirm: "CROSS", start: "OPTIONS", back: "CIRCLE", help: "SQUARE", scores: "TRIANGLE")
}

public final class Session {
    public static let authenticTickHz: Double = 50.0 * 39.0 / 64.0 // ~30.46875 Hz (game_speed = 32)
    public static let authenticPeriod: Double = 1.0 / authenticTickHz

    public let sim = StarshipSim()
    public var screen: GameScreen = .frontiersTitle
    public var overlay: OverlayPage = .none
    private var screenBeforeOverlay: GameScreen = .frontiersTitle
    public var paused = false

    // User preferences (persisted in UserDefaults when persistDefaults == true)
    public var hiresMode = false
    public var phosphor: Phosphor = .classic
    public var scanlines = true
    public var authenticFps = false
    public var soundEnabled = true
    public var controlMode: ControlMode = .keys
    public var showKeyStrip = true
    /// Set while a controller is connected, so that the prompts can name its buttons
    public var padNames: PadNames?
    private var debriefSince = 0.0

    // Frontiers spinning 128-star globe state
    public var frontierStars: [StarPoint] = []
    private var frontierUpdatesRemaining = 162
    private var frontierAccumulator = 0.0

    // Simulation accumulator
    private var simAccumulator = 0.0
    /// Presses that act once, kept until the simulation next moves: it takes about 30 steps a second, so half of the frames have none.
    private var waiting = GameControls()
    public var renderTime: Double = 0

    // Records & Name entry
    public var records: StarFleetRecords
    private let recordsURL: URL?
    public var enteredName: String = ""
    public var latestDebrief: CommandDebrief? = nil
    public var lastHighScoreRank: Int? = nil

    // Event queue
    public private(set) var events: [GameEvent] = []
    private let persistDefaults: Bool

    public init(recordsURL: URL? = StarFleetRecords.defaultURL(), persistDefaults: Bool = true) {
        self.recordsURL = recordsURL
        self.persistDefaults = persistDefaults
        self.records = StarFleetRecords.load(from: recordsURL)

        if persistDefaults {
            let ud = UserDefaults.standard
            if ud.object(forKey: "sc_hiresMode") != nil {
                hiresMode = ud.bool(forKey: "sc_hiresMode")
            }
            if let pStr = ud.string(forKey: "sc_phosphor"), let p = Phosphor(rawValue: pStr) {
                phosphor = p
            }
            if ud.object(forKey: "sc_authenticFps") != nil {
                authenticFps = ud.bool(forKey: "sc_authenticFps")
            }
            if ud.object(forKey: "sc_soundEnabled") != nil {
                soundEnabled = ud.bool(forKey: "sc_soundEnabled")
            }
            if ud.object(forKey: "sc_rotDamper") != nil {
                sim.rotDamper = ud.bool(forKey: "sc_rotDamper")
            }
            if ud.object(forKey: "sc_starshipLargeTorpedoes") != nil {
                sim.starshipLargeTorpedoes = ud.bool(forKey: "sc_starshipLargeTorpedoes")
            }
            if ud.object(forKey: "sc_enemyLargeTorpedoes") != nil {
                sim.enemyLargeTorpedoes = ud.bool(forKey: "sc_enemyLargeTorpedoes")
            }
            if let cStr = ud.string(forKey: "sc_controlMode"), let c = ControlMode(rawValue: cStr) {
                controlMode = c
            }
        }
        initFrontierStars()
    }

    public var framesPerSecond: Double {
        authenticFps ? Self.authenticTickHz : 60.0
    }

    public func drainEvents() -> [GameEvent] {
        defer { events.removeAll(keepingCapacity: true) }
        return events
    }

    private func savePrefs() {
        guard persistDefaults else { return }
        let ud = UserDefaults.standard
        ud.set(hiresMode, forKey: "sc_hiresMode")
        ud.set(phosphor.rawValue, forKey: "sc_phosphor")
        ud.set(authenticFps, forKey: "sc_authenticFps")
        ud.set(soundEnabled, forKey: "sc_soundEnabled")
        ud.set(sim.rotDamper, forKey: "sc_rotDamper")
        ud.set(sim.starshipLargeTorpedoes, forKey: "sc_starshipLargeTorpedoes")
        ud.set(sim.enemyLargeTorpedoes, forKey: "sc_enemyLargeTorpedoes")
        ud.set(controlMode.rawValue, forKey: "sc_controlMode")
    }

    public func initFrontierStars() {
        frontierStars = (0..<128).map { i in
            StarPoint(
                xFrac: 0x80,
                xPix: EnemyData.frontierStarPositionsX[i],
                yFrac: 0x80,
                yPix: EnemyData.frontierStarPositionsY[i]
            )
        }
        frontierUpdatesRemaining = 162
    }

    private func stepFrontierStars() {
        frontierUpdatesRemaining -= 1
        if frontierUpdatesRemaining <= 0 {
            initFrontierStars()
            return
        }
        var p = Math6502.RotationParams()
        p.eorMask = 0x00
        p.rotMag = 5
        p.cosine = Math6502.starshipRotationCosineTable[5] // $CE
        p.sineMag = Math6502.starshipRotationSineTable[5]   // $0A
        p.velHigh = 1
        p.velLow = 1
        for i in 0..<frontierStars.count {
            var st = frontierStars[i]
            Math6502.updateObjectPosition16(
                xFrac: &st.xFrac, xPix: &st.xPix,
                yFrac: &st.yFrac, yPix: &st.yPix,
                params: p
            )
            frontierStars[i] = st
        }
    }

    // MARK: - Frame Step

    private func keepPresses(_ c: GameControls) {
        if c.launchPort || c.launchStarboard {
            waiting.launchPort = c.launchPort
            waiting.launchStarboard = c.launchStarboard
        }
        if c.shieldsOn || c.shieldsOff || c.shieldsAuto {
            waiting.shieldsOn = c.shieldsOn
            waiting.shieldsOff = c.shieldsOff
            waiting.shieldsAuto = c.shieldsAuto
        }
        if let on = c.rotDamperOn { waiting.rotDamperOn = on }
        if let on = c.velDamperOn { waiting.velDamperOn = on }
    }

    public func step(_ controls: GameControls, dt: Double) {
        renderTime += dt
        if screen != .playing { waiting = GameControls() }

        if overlay != .none {
            events.append(.engineStop)
            return
        }

        switch screen {
        case .frontiersTitle:
            sim.rng.rnd1 &+= 1
            frontierAccumulator += dt
            let stepPeriod = 1.0 / 50.0
            var steps = 0
            while frontierAccumulator >= stepPeriod && steps < 4 {
                frontierAccumulator -= stepPeriod
                stepFrontierStars()
                steps += 1
            }
            events.append(.engineStop)

        case .combatPrep, .debriefing, .nameEntry:
            events.append(.engineStop)

        case .playing:
            if paused {
                events.append(.engineStop)
                return
            }
            keepPresses(controls)
            simAccumulator += dt
            var steps = 0
            var didStep = false
            while simAccumulator >= Self.authenticPeriod && steps < 3 {
                simAccumulator -= Self.authenticPeriod
                steps += 1
                didStep = true

                var ci = CombatInputs()
                ci.rotate = controls.rotate
                ci.thrust = controls.thrust
                ci.fire = controls.fire
                ci.launchPort = waiting.launchPort
                ci.launchStarboard = waiting.launchStarboard
                ci.shieldsOn = waiting.shieldsOn
                ci.shieldsOff = waiting.shieldsOff
                ci.shieldsAuto = waiting.shieldsAuto
                ci.rotDamperOn = waiting.rotDamperOn
                ci.velDamperOn = waiting.velDamperOn
                waiting = GameControls()

                sim.step(inputs: ci)

                if ci.rotDamperOn != nil { savePrefs() }

                for ev in sim.tickEvents {
                    switch ev {
                    case .starshipTorpedo: events.append(.starshipTorpedo)
                    case .enemyTorpedo: events.append(.enemyTorpedo)
                    case .enemyHit: events.append(.enemyHit)
                    case .starshipHit: events.append(.starshipHit)
                    case .enemyExploded: events.append(.enemyExploded)
                    case .enemyCollision: events.append(.enemyCollision)
                    case .lowEnergyBeep: events.append(.lowEnergyBeep)
                    case .escapeCapsuleBeep(let cd): events.append(.escapeCapsuleBeep(countdown: cd))
                    case .starshipExplosionStep(let v, let p): events.append(.starshipExplosionStep(volume: v, pitch: p))
                    }
                }
                if sim.rumbleIntensity > 0 {
                    events.append(.rumble(low: sim.rumbleIntensity, high: sim.rumbleIntensity * 0.65, ms: 180))
                }

                if sim.commandFinished {
                    latestDebrief = sim.pendingDebrief
                    screen = .debriefing
                    debriefSince = renderTime
                    events.append(.engineStop)
                    return
                }
            }
            if steps == 3 { simAccumulator = 0 }
            if didStep {
                let (pitch, vol) = sim.enginePitchAndVolume
                if vol > 0 && pitch > 0 {
                    // Map pitch 1..15 to engine band 0..15
                    let band = min(max(pitch - 1, 0), 15)
                    events.append(.engine(band: band))
                } else {
                    events.append(.engineStop)
                }
            }
        }
    }

    // MARK: - Navigation & Key Actions

    /// Handles Return / Space continuation. Returns `true` if a game transition occurred
    /// (so Space shouldn't immediately fire a torpedo on frame 1).
    @discardableResult
    public func continueKey() -> Bool {
        if overlay != .none {
            overlay = .none
            screen = screenBeforeOverlay
            return true
        }
        switch screen {
        case .frontiersTitle:
            // Seed rnd_2 from rnd_1 (`return_pressed`, lines 1196–1200)
            sim.rng.rnd2 = sim.rng.rnd1 ^ 0xCD
            if (sim.rng.rnd1 | sim.rng.rnd2) == 0 { sim.rng.rnd1 = 1 }
            screen = .combatPrep
            return true

        case .combatPrep:
            launchCommand(newGame: latestDebrief == nil)
            return true

        case .playing:
            if paused {
                paused = false
                return true
            }
            return false

        case .debriefing:
            guard let debrief = latestDebrief else {
                screen = .frontiersTitle
                return true
            }
            if debrief.allowedAnotherCommand {
                screen = .combatPrep
            } else if records.qualifies(score: debrief.totalScore) {
                enteredName = ""
                lastHighScoreRank = nil
                screen = .nameEntry
            } else {
                latestDebrief = nil
                initFrontierStars()
                screen = .frontiersTitle
            }
            return true

        case .nameEntry:
            commitHighScore()
            return true
        }
    }

    /// The controller on every screen but combat itself, and the pause button there. Returns `true` if the
    /// press was used, so that the same press doesn't fire a torpedo.
    @discardableResult
    public func pad(_ press: PadPress) -> Bool {
        if overlay != .none {
            switch press {
            case .confirm, .start, .back: escape()
            case .help: openOverlay(.controls)
            case .scores: openOverlay(.records)
            default: return false
            }
            return true
        }
        switch (screen, press) {
        case (.playing, .start):
            functionKey(2)
        case (.playing, .confirm) where paused:
            paused = false
        case (.playing, .help) where paused, (.frontiersTitle, .help), (.combatPrep, .help):
            openOverlay(.controls)
        case (.playing, .scores) where paused, (.frontiersTitle, .scores), (.combatPrep, .scores):
            openOverlay(.records)
        case (.frontiersTitle, .start), (.frontiersTitle, .confirm):
            functionKey(1) // straight into combat
        case (.frontiersTitle, .back), (.combatPrep, .confirm), (.combatPrep, .start):
            continueKey()
        case (.combatPrep, .back):
            escape()
        case (.debriefing, .confirm), (.debriefing, .start):
            // The last shots of a lost battle mustn't skip the report
            guard renderTime - debriefSince > 0.8 else { return false }
            continueKey()
        case (.nameEntry, _):
            padName(press)
        default:
            return false
        }
        return true
    }

    /// The name, a letter at a time: up and down change the last letter
    private func padName(_ press: PadPress) {
        let letters = Array(" ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-")
        switch press {
        case .up, .down:
            let last = enteredName.last.flatMap { letters.firstIndex(of: Character($0.uppercased())) } ?? 0
            enteredName = String(enteredName.dropLast()) + String(letters[(last + (press == .up ? 1 : letters.count - 1)) % letters.count])
        case .confirm, .right:
            if !enteredName.isEmpty && enteredName.count < 13 { enteredName.append(" ") }
        case .back, .left:
            backspaceNameEntry()
        case .start:
            continueKey()
        case .help, .scores:
            break
        }
    }

    private func launchCommand(newGame: Bool) {
        paused = false
        simAccumulator = 0
        if newGame {
            sim.startNewGame(preserveRotDamper: true)
        } else {
            sim.prepareNextCommand()
        }
        screen = .playing
    }

    public func commitHighScore() {
        let score = latestDebrief?.totalScore ?? sim.totalScore
        lastHighScoreRank = records.insert(name: enteredName, score: score)
        records.save(to: recordsURL)
        latestDebrief = nil
        screen = .frontiersTitle
        openOverlay(.records)
    }

    public func handleNameEntryCharacter(_ ch: Character) {
        guard screen == .nameEntry && overlay == .none else { return }
        if ch.asciiValue == 8 || ch.asciiValue == 127 {
            if !enteredName.isEmpty { enteredName.removeLast() }
            return
        }
        guard let ascii = ch.asciiValue, ascii >= 0x20, ascii <= 0x7E else { return }
        if enteredName.count < 13 {
            enteredName.append(ch)
        }
    }

    public func backspaceNameEntry() {
        guard screen == .nameEntry && overlay == .none else { return }
        if !enteredName.isEmpty { enteredName.removeLast() }
    }

    public func escape() {
        if overlay != .none {
            overlay = .none
            screen = screenBeforeOverlay
            return
        }
        if screen == .playing {
            paused = false
            latestDebrief = nil
            initFrontierStars()
            screen = .frontiersTitle
            events.append(.engineStop)
        } else if screen == .combatPrep || screen == .debriefing {
            latestDebrief = nil
            initFrontierStars()
            screen = .frontiersTitle
        }
    }

    public func openOverlay(_ page: OverlayPage) {
        if overlay == page {
            overlay = .none
            screen = screenBeforeOverlay
            return
        }
        if overlay == .none {
            screenBeforeOverlay = screen
            if screen == .playing { paused = true }
        }
        overlay = page
    }

    /// Combat Preparation key '0'..'9' (matching lines 8254–8294)
    public func prepKey(_ digit: Int) {
        guard screen == .combatPrep && overlay == .none else { return }
        switch digit {
        case 0: openOverlay(.controls)
        case 1: openOverlay(.records)
        case 2: setSound(true)
        case 3: setSound(false)
        case 4: setStarshipLargeTorpedoes(false)
        case 5: setStarshipLargeTorpedoes(true)
        case 6: setEnemyLargeTorpedoes(false)
        case 7: setEnemyLargeTorpedoes(true)
        case 8: setControlMode(.keys)
        case 9: setControlMode(.joystick)
        default: break
        }
    }

    public func setSound(_ on: Bool) {
        soundEnabled = on
        if !on { events.append(.engineStop) }
        savePrefs()
    }

    public func setStarshipLargeTorpedoes(_ large: Bool) {
        sim.starshipLargeTorpedoes = large
        savePrefs()
    }

    public func setEnemyLargeTorpedoes(_ large: Bool) {
        sim.enemyLargeTorpedoes = large
        savePrefs()
    }

    public func setControlMode(_ mode: ControlMode) {
        controlMode = mode
        savePrefs()
    }

    /// The BBC's 30.5 frames a second, or a smooth 60 (the T key)
    public func toggleTiming() {
        authenticFps.toggle()
        savePrefs()
    }

    public func cyclePhosphor() {
        phosphor = phosphor.next
        savePrefs()
    }

    public func cycleShields() {
        guard screen == .playing && overlay == .none else { return }
        switch sim.shieldMode {
        case .auto:
            sim.automaticShields = false
            if sim.scannerFailureDuration > 0 { sim.shieldsActiveBeforeFailure = true }
            else { sim.shieldsActive = true }
        case .on:
            sim.automaticShields = false
            if sim.scannerFailureDuration > 0 { sim.shieldsActiveBeforeFailure = false }
            else { sim.shieldsActive = false }
        case .off:
            sim.automaticShields = true
        }
    }

    /// Function key `1..12` from hardware F-keys or clicking the bottom strip.
    /// Returns `true` if the host should toggle full screen (F10).
    @discardableResult
    public func functionKey(_ f: Int) -> Bool {
        switch f {
        case 1: // F1: Play / Resume
            if overlay != .none {
                overlay = .none
                screen = screenBeforeOverlay
            }
            if screen == .playing {
                if paused { paused = false }
            } else if screen == .frontiersTitle {
                _ = continueKey()
                _ = continueKey() // Launch right into combat from title via F1 PLAY!
            } else {
                _ = continueKey()
            }
            return false

        case 2: // F2: Pause (in combat)
            if screen == .playing && overlay == .none {
                paused.toggle()
                if paused { events.append(.engineStop) }
            }
            return false

        case 3: // F3: Sound ON/OFF
            setSound(!soundEnabled)
            return false

        case 4: // F4: Shields cycle (in combat)
            cycleShields()
            return false

        case 5: // F5: Star-Fleet Records
            openOverlay(.records)
            return false

        case 6: // F6: The list of keys
            openOverlay(.controls)
            return false

        case 7: // F7: Rotation dampers toggle
            sim.rotDamper.toggle()
            savePrefs()
            return false

        case 8: // F8: Fly with the keyboard or a controller
            setControlMode(controlMode.next)
            return false

        case 9: // F9: Velocity dampers toggle
            sim.velDamper.toggle()
            savePrefs()
            return false

        case 10: // F10: Full Screen (handled by host AppDelegate)
            return true

        case 11: // F11: Back to the title
            if overlay != .none { escape() }
            if screen != .frontiersTitle { escape() }
            return false

        case 12: // F12: Display (BBC Mode 4 vs Hi-Res)
            hiresMode.toggle()
            events.append(.hiresChanged(hiresMode))
            savePrefs()
            return false

        default:
            return false
        }
    }
}
