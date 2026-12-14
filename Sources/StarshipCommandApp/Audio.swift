import AVFoundation
import StarshipCommandCore

/// Procedural audio engine: preloads BBC and Hi-Res sound effect pools and crossfaded
/// engine RPM loop bands using AVAudioPlayer.
final class Audio {
    var enabled = true
    let volume: Float = 0.70
    private(set) var hiresMode = false

    private var bbcEngine: [AVAudioPlayer?] = []
    private var hiresEngine: [AVAudioPlayer?] = []
    private var bbcEffects: [String: [AVAudioPlayer]] = [:]
    private var hiresEffects: [String: [AVAudioPlayer]] = [:]
    private var cursor: [String: Int] = [:]
    private var band = -1
    private var fadingOut = Set<ObjectIdentifier>()

    private var lowEnergyCooldown = 0.0
    private var escapeBeepCooldown = 0.0

    init(enabled: Bool = true) {
        self.enabled = enabled
        guard enabled else { return }

        for b in 0..<SoundSynth.engineBands {
            bbcEngine.append(Self.player(SoundSynth.engineBBC(band: b), loop: true))
            hiresEngine.append(Self.player(SoundSynth.engineHiRes(band: b), loop: true))
        }

        func loadSet(hires: Bool, into dict: inout [String: [AVAudioPlayer]]) {
            func fx(_ name: String, _ samples: [Int16]) {
                dict[name] = (0..<3).compactMap { _ in Self.player(samples, loop: false) }
            }
            fx("starshipTorpedo", SoundSynth.starshipTorpedo(hires: hires))
            fx("enemyTorpedo", SoundSynth.enemyTorpedo(hires: hires))
            fx("enemyHit", SoundSynth.enemyHit(hires: hires))
            fx("starshipHit", SoundSynth.starshipHit(hires: hires))
            fx("enemyCollision", SoundSynth.enemyCollision(hires: hires))
            fx("enemyExploded", SoundSynth.enemyExplosion(hires: hires))
            fx("starshipExploded", SoundSynth.starshipExplosion(hires: hires))
            fx("lowEnergy", SoundSynth.lowEnergyBeep(hires: hires))
            fx("escapeBeep", SoundSynth.escapeCapsuleBeep(hires: hires))
        }

        loadSet(hires: false, into: &bbcEffects)
        loadSet(hires: true, into: &hiresEffects)
    }

    private static func player(_ samples: [Int16], loop: Bool) -> AVAudioPlayer? {
        guard let p = try? AVAudioPlayer(data: SoundSynth.wav(samples)) else { return nil }
        p.numberOfLoops = loop ? -1 : 0
        p.volume = 0.55
        p.prepareToPlay()
        return p
    }

    private func enginePlayer(_ b: Int) -> AVAudioPlayer? {
        guard b >= 0 else { return nil }
        let set = hiresMode ? hiresEngine : bbcEngine
        return b < set.count ? set[b] : nil
    }

    private static let fade: TimeInterval = 0.06

    private func fadeIn(_ p: AVAudioPlayer?, _ vol: Float) {
        guard let p else { return }
        fadingOut.remove(ObjectIdentifier(p))
        if !p.isPlaying {
            p.volume = 0
            p.play()
        }
        p.setVolume(vol, fadeDuration: Self.fade)
    }

    private func fadeOut(_ p: AVAudioPlayer?) {
        guard let p, p.isPlaying else { return }
        let id = ObjectIdentifier(p)
        fadingOut.insert(id)
        p.setVolume(0, fadeDuration: Self.fade)
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.fade + 0.02) { [weak self, weak p] in
            guard let self, let p, self.fadingOut.contains(id) else { return }
            self.fadingOut.remove(id)
            p.stop()
        }
    }

    func setHires(_ on: Bool) {
        guard hiresMode != on else { return }
        let old = enginePlayer(band)
        hiresMode = on
        if band >= 0 {
            fadeOut(old)
            fadeIn(enginePlayer(band), volume * 0.45)
        }
    }

    func setEngine(band newBand: Int) {
        guard enabled else { stopEngine(); return }
        let b = min(max(newBand, 0), SoundSynth.engineBands - 1)
        let vol = volume * 0.45
        if b != band {
            fadeOut(enginePlayer(band))
            band = b
            fadeIn(enginePlayer(band), vol)
        } else if let p = enginePlayer(band), !p.isPlaying || fadingOut.contains(ObjectIdentifier(p)) {
            fadeIn(p, vol)
        }
    }

    func stopEngine() {
        if band >= 0 {
            fadeOut(enginePlayer(band))
            band = -1
        }
    }

    func play(_ name: String) {
        guard enabled else { return }
        let table = hiresMode ? hiresEffects : bbcEffects
        guard let pool = table[name], !pool.isEmpty else { return }
        let i = (cursor[name] ?? 0) % pool.count
        cursor[name] = (i + 1) % pool.count
        let p = pool[i]
        if p.isPlaying { p.stop() }
        p.volume = volume
        p.currentTime = 0
        p.play()
    }

    func playLowEnergy() {
        guard enabled, lowEnergyCooldown <= 0 else { return }
        play("lowEnergy")
        lowEnergyCooldown = 0.25
    }

    func playEscapeBeep() {
        guard enabled, escapeBeepCooldown <= 0 else { return }
        play("escapeBeep")
        escapeBeepCooldown = 0.12
    }

    func updateCooldowns(_ dt: Double) {
        lowEnergyCooldown = max(lowEnergyCooldown - dt, 0)
        escapeBeepCooldown = max(escapeBeepCooldown - dt, 0)
    }

    func silence() { stopEngine() }
}
