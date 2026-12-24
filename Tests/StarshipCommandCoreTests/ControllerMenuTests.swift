import XCTest
@testable import StarshipCommandCore

/// The whole game from the controller: no keyboard needed.
final class ControllerMenuTests: XCTestCase {
    private func session() -> Session { Session(recordsURL: nil, persistDefaults: false) }

    func testBackOpensPreparationAndConfirmStartsTheGame() {
        let s = session()
        XCTAssertTrue(s.pad(.back)); XCTAssertEqual(s.screen, .combatPrep)
        XCTAssertTrue(s.pad(.back)); XCTAssertEqual(s.screen, .frontiersTitle)
        s.pad(.back); s.pad(.confirm); XCTAssertEqual(s.screen, .playing)
        s.escape(); XCTAssertEqual(s.screen, .frontiersTitle)
        XCTAssertTrue(s.pad(.confirm)); XCTAssertEqual(s.screen, .playing)
        XCTAssertFalse(s.pad(.confirm), "in combat it is the fire button")
    }

    func testStartLaunchesPausesAndResumes() {
        let s = session()
        s.pad(.start); XCTAssertEqual(s.screen, .playing); XCTAssertFalse(s.paused)
        s.pad(.start); XCTAssertTrue(s.paused)
        s.pad(.start); XCTAssertFalse(s.paused)
        s.pad(.start); XCTAssertTrue(s.pad(.confirm)); XCTAssertFalse(s.paused)
        for p in [PadPress.back, .help, .scores, .up, .down, .left, .right] { XCTAssertFalse(s.pad(p)) }
        XCTAssertEqual(s.overlay, .none); XCTAssertFalse(s.paused)
    }

    func testKeyListAndHiScoresOpenAndClose() {
        let s = session()
        s.pad(.help); XCTAssertEqual(s.overlay, .controls)
        s.pad(.scores); XCTAssertEqual(s.overlay, .records)
        s.pad(.back); XCTAssertEqual(s.overlay, .none); XCTAssertEqual(s.screen, .frontiersTitle)
    }

    func testNameEntryAndTheReport() {
        let s = session()
        s.latestDebrief = AwardsEvaluator.buildDebrief(commandNumber: 1, starshipType: 0, escapeCapsuleLaunched: false, escapeCapsuleDestroyed: false,
                                                       totalScore: 5000, previousTotalScore: 0, bonusByte: 0)
        s.screen = .debriefing
        XCTAssertFalse(s.pad(.confirm), "a last shot doesn't skip the report")
        s.step(GameControls(), dt: 1)
        s.pad(.confirm); XCTAssertEqual(s.screen, .nameEntry)
        s.pad(.up); s.pad(.up); s.pad(.confirm); s.pad(.up); s.pad(.right); s.pad(.up); s.pad(.down); s.pad(.down); XCTAssertEqual(s.enteredName, "BA-")
        s.pad(.back); s.pad(.confirm); XCTAssertEqual(s.enteredName, "BA ")
        s.pad(.start); XCTAssertEqual(s.records.entries.first?.name, "BA"); XCTAssertEqual(s.overlay, .records)
        s.pad(.confirm); XCTAssertEqual(s.screen, .frontiersTitle); XCTAssertEqual(s.overlay, .none)
    }
}
