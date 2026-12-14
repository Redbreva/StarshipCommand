// Deterministic scripted combat + command debrief trace for regression testing.

import Foundation

public enum Trace {
    public static func run(frames: Int = 360) -> String {
        let s = Session(recordsURL: nil, persistDefaults: false)
        s.authenticFps = true
        s.sim.rng = Rng6502(rnd1: 0xCA, rnd2: 0x42)

        // Advance from Frontiers -> Combat Prep -> Playing
        _ = s.continueKey()
        _ = s.continueKey()

        var out: [String] = []
        let dt = Session.authenticPeriod
        for f in 0..<frames {
            var c = GameControls()
            if f >= 5 && f < 25 { c.rotate = 1 }
            if f >= 30 && f < 50 { c.thrust = -1 }
            if f % 4 == 0 && f < 160 { c.fire = true }
            if f == 170 { c.shieldsOn = true }
            if f == 200 { c.launchPort = true }

            s.step(c, dt: dt)
            _ = s.drainEvents()

            if f % 30 == 0 || s.screen != .playing {
                let sim = s.sim
                out.append(
                    "f=\(f) scr=\(s.screen.rawValue) cmd=\(sim.commandNumber) " +
                    "vel=\(sim.velHigh).\(sim.velLow) rot=\(sim.rotation) " +
                    "eng=\(sim.energy) sh=\(sim.shieldMode.rawValue) " +
                    "score=\(sim.totalScore)"
                )
            }
            if s.screen == .debriefing {
                if let d = s.latestDebrief {
                    out.append("debrief survived=\(d.survived) allow=\(d.allowedAnotherCommand) emotion=\(d.emotion?.word ?? "none") award=\(d.careerOutcome ?? "none")")
                }
                break
            }
        }
        return out.joined(separator: "\n") + "\n"
    }
}
