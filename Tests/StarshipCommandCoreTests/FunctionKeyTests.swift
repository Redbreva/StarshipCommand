import XCTest
@testable import StarshipCommandCore

/// The function keys do what they do in the other games of the set.
final class FunctionKeyTests: XCTestCase {
    private func playing() -> Session {
        let s = Session(recordsURL: nil, persistDefaults: false)
        s.functionKey(1)
        XCTAssertEqual(s.screen, .playing)
        return s
    }

    func testPauseIsF2AndF1Resumes() {
        let s = playing()
        s.functionKey(2); XCTAssertTrue(s.paused)
        s.functionKey(2); XCTAssertFalse(s.paused)
        s.functionKey(2); s.functionKey(1); XCTAssertFalse(s.paused)
    }

    func testSoundShieldsAndDampers() {
        let s = playing()
        let (sound, shields, rot, vel) = (s.soundEnabled, s.sim.shieldMode, s.sim.rotDamper, s.sim.velDamper)
        s.functionKey(3); XCTAssertNotEqual(s.soundEnabled, sound)
        s.functionKey(4); XCTAssertNotEqual(s.sim.shieldMode, shields)
        s.functionKey(7); XCTAssertNotEqual(s.sim.rotDamper, rot)
        s.functionKey(9); XCTAssertNotEqual(s.sim.velDamper, vel)
        XCTAssertFalse(s.paused)
    }

    func testTitleIsF11FromAnywhere() {
        let s = playing()
        s.functionKey(11); XCTAssertEqual(s.screen, .frontiersTitle)
        s.functionKey(11); XCTAssertEqual(s.screen, .frontiersTitle)
        s.functionKey(1); s.functionKey(6); XCTAssertEqual(s.overlay, .controls)
        s.functionKey(11); XCTAssertEqual(s.overlay, .none); XCTAssertEqual(s.screen, .frontiersTitle); XCTAssertFalse(s.paused)
    }

    func testTimingHasItsOwnKey() {
        let s = playing(), before = s.authenticFps
        for f in 1...12 where f != 12 { s.functionKey(f) }
        XCTAssertEqual(s.authenticFps, before)
        s.toggleTiming(); XCTAssertNotEqual(s.authenticFps, before)
    }
}
