import XCTest
@testable import StarshipCommandCore

/// A key pressed for a single frame must always work, though the simulation doesn't move in every frame.
final class QuickPressTests: XCTestCase {
    private let frame = 1.0 / 60.0

    private func playing() -> Session {
        let s = Session(recordsURL: nil, persistDefaults: false)
        s.pad(.confirm)
        XCTAssertEqual(s.screen, .playing)
        return s
    }

    /// One frame with the press and three without, a frame later each time, so that it falls everywhere between two steps.
    private func press(_ s: Session, _ n: Int, _ set: (inout GameControls) -> Void) {
        s.sim.scannerFailureDuration = 0 // the attackers can break the scanners, which holds the shields up
        for _ in 0..<(n % 3) { s.step(GameControls(), dt: frame) }
        var c = GameControls()
        set(&c)
        s.step(c, dt: frame)
        for _ in 0..<3 { s.step(GameControls(), dt: frame) }
    }

    func testShieldsAndDampersHearEveryPress() {
        let s = playing()
        // A hit may break the scanners in the middle of a press: the choice is then kept for when they work again
        var shields: ShieldMode {
            guard !s.sim.automaticShields, s.sim.scannerFailureDuration > 0 else { return s.sim.shieldMode }
            return s.sim.shieldsActiveBeforeFailure ? .on : .off
        }
        for n in 0..<100 {
            s.sim.energy = 2000
            press(s, n) { $0.shieldsOn = true }
            XCTAssertEqual(shields, .on, "B, press \(n)")
            press(s, n + 1) { $0.shieldsOff = true }
            XCTAssertEqual(shields, .off, "V, press \(n)")
            press(s, n + 2) { $0.shieldsAuto = true }
            XCTAssertEqual(shields, .auto, "C, press \(n)")
            press(s, n) { $0.rotDamperOn = false }
            XCTAssertFalse(s.sim.rotDamper)
            press(s, n + 1) { $0.rotDamperOn = true }
            XCTAssertTrue(s.sim.rotDamper)
            press(s, n) { $0.velDamperOn = true }
            XCTAssertTrue(s.sim.velDamper)
            press(s, n + 1) { $0.velDamperOn = false }
            XCTAssertFalse(s.sim.velDamper)
            guard s.screen == .playing else { return XCTFail("the ship was lost at press \(n)") }
        }
    }

    func testTheCapsuleHearsEveryPress() {
        for n in 0..<20 {
            let s = playing()
            press(s, n) { $0.launchPort = true }
            XCTAssertTrue(s.sim.escapeCapsuleLaunched, "press \(n)")
        }
    }

    func testTheLastOfTwoPressesWins() {
        let s = playing()
        var on = GameControls(), off = GameControls()
        on.shieldsOn = true
        off.shieldsOff = true
        s.step(on, dt: 0.001)
        s.step(off, dt: 0.001)
        for _ in 0..<4 { s.step(GameControls(), dt: frame) }
        XCTAssertEqual(s.sim.shieldMode, .off)
    }

    func testAPressIsNotKeptForTheNextGame() {
        let s = playing()
        var c = GameControls()
        c.launchPort = true
        s.step(c, dt: 0.001)
        s.escape()
        XCTAssertEqual(s.screen, .frontiersTitle)
        s.step(GameControls(), dt: frame)
        s.pad(.confirm)
        for _ in 0..<10 { s.step(GameControls(), dt: frame) }
        XCTAssertFalse(s.sim.escapeCapsuleLaunched)
    }
}
