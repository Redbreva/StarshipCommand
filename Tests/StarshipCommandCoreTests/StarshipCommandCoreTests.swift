import XCTest
@testable import StarshipCommandCore

final class StarshipCommandCoreTests: XCTestCase {
    func testAll11StarshipsDecodeNonEmptyAndSymmetric() {
        XCTAssertEqual(ShipData.starships.count, 11)
        for ship in ShipData.starships {
            XCTAssertEqual(ship.rawBytes.count, 32, "Ship \(ship.name) must be 32 bytes")
            let litCount = ship.bitmap.flatMap { $0 }.filter { $0 }.count
            XCTAssertGreaterThan(litCount, 40, "Ship \(ship.name) has too few lit pixels")
        }
        // Verify ship 1 top row matches `.#.....#.....#..`
        let row0 = ShipData.starships[0].bitmap[0].map { $0 ? "#" : "." }.joined()
        XCTAssertEqual(row0, ".#.....#.....#..")
        // Verify ship 1 row 8 matches `#####.###.#####.`
        let row8 = ShipData.starships[0].bitmap[8].map { $0 ? "#" : "." }.joined()
        XCTAssertEqual(row8, "#####.###.#####.")
    }

    func testAll6EnemiesExpand32Angles() {
        XCTAssertEqual(EnemyData.enemies.count, 6)
        for (i, def) in EnemyData.enemies.enumerated() {
            let expanded = def.expandAll32Angles()
            XCTAssertEqual(expanded.count, 32)
            let expectedArcs = (i == 5) ? 6 : 5
            for a in 0..<32 {
                XCTAssertEqual(expanded[a].count, expectedArcs)
            }
            // Verify 90-degree rotation consistency (angle 8 = +90 deg of angle 0)
            for k in 0..<expectedArcs {
                XCTAssertEqual(expanded[8][k].dx, -expanded[0][k].dy)
                XCTAssertEqual(expanded[8][k].dy, expanded[0][k].dx)
                XCTAssertEqual(expanded[8][k].startAngle, (expanded[0][k].startAngle &+ 8) & 31)
                XCTAssertEqual(expanded[8][k].length, expanded[0][k].length)
            }
        }
    }

    func testAtan2CoversCardinalDirections() {
        XCTAssertEqual(Math6502.angleToCenter(x: 0x7F, y: 0x40), 0x00) // Up
        XCTAssertEqual(Math6502.angleToCenter(x: 0xC0, y: 0x7F), 0x08) // Right
        XCTAssertEqual(Math6502.angleToCenter(x: 0x7F, y: 0xC0), 0x10) // Down
        XCTAssertEqual(Math6502.angleToCenter(x: 0x40, y: 0x7F), 0x18) // Left
    }

    func testOriginalRandomBonusQuirkDistribution() {
        // Exact probabilities from TobyLobster README:
        // <= 40: 0%, 50: 25%, 60: 50%, 70: 75%, >= 80: 100%
        func passCount(score: Int) -> Int {
            var count = 0
            for roll: UInt8 in 0..<64 {
                if AwardsEvaluator.evaluateEmotion(commandScore: score, bonusByte: roll).allowedAnotherCommand {
                    count += 1
                }
            }
            return count
        }
        XCTAssertEqual(passCount(score: 40), 0)
        XCTAssertEqual(passCount(score: 41), 1)
        XCTAssertEqual(passCount(score: 50), 16)
        XCTAssertEqual(passCount(score: 60), 32)
        XCTAssertEqual(passCount(score: 70), 48)
        XCTAssertEqual(passCount(score: 80), 64)
        XCTAssertEqual(AwardsEvaluator.evaluateEmotion(commandScore: 600, bonusByte: 0), .delighted)
    }

    func test2022CareerAdjectivesAndAwards() {
        XCTAssertEqual(AwardsEvaluator.careerAdjective(commandNumber: 1), "all-too-brief")
        XCTAssertEqual(AwardsEvaluator.careerAdjective(commandNumber: 2), "short")
        XCTAssertEqual(AwardsEvaluator.careerAdjective(commandNumber: 4), "fairly short")
        XCTAssertEqual(AwardsEvaluator.careerAdjective(commandNumber: 6), "fairly long")
        XCTAssertEqual(AwardsEvaluator.careerAdjective(commandNumber: 8), "long")
        XCTAssertEqual(AwardsEvaluator.careerAdjective(commandNumber: 10), "distinguished")

        XCTAssertEqual(AwardsEvaluator.awardOutcome(totalScore: 0, escapedAlive: false), "list your name on the Pluto monument")
        XCTAssertEqual(AwardsEvaluator.awardOutcome(totalScore: 1000, escapedAlive: false), "rename the Academy after you")
        XCTAssertEqual(AwardsEvaluator.awardOutcome(totalScore: 0, escapedAlive: true), "court-martial you for cowardice")
        XCTAssertEqual(AwardsEvaluator.awardOutcome(totalScore: 1000, escapedAlive: true), "elect you President of the Solar Federation")
    }

    func testCommandDifficultyRampAndShipRotation() {
        let sim = StarshipSim()
        sim.startNewGame(preserveRotDamper: false)
        XCTAssertEqual(sim.commandNumber, 1)
        XCTAssertEqual(sim.starshipType, 0)
        XCTAssertEqual(sim.enemyPairIndex, 0)
        XCTAssertEqual(sim.difficulty.desiredIntactVelocity, 12)
        XCTAssertEqual(sim.difficulty.maxStars, 17)
        XCTAssertTrue(sim.rotDamper)

        sim.prepareNextCommand()
        XCTAssertEqual(sim.commandNumber, 2)
        XCTAssertEqual(sim.starshipType, 1)
        XCTAssertEqual(sim.enemyPairIndex, 1)
        XCTAssertEqual(sim.difficulty.desiredIntactVelocity, 18)
        XCTAssertEqual(sim.difficulty.maxStars, 15)

        sim.prepareNextCommand()
        XCTAssertEqual(sim.commandNumber, 3)
        XCTAssertEqual(sim.difficulty.desiredIntactVelocity, 24)
        XCTAssertEqual(sim.difficulty.maxStars, 13)
    }

    func testEnergyShieldsAndEscapeCapsule() {
        let sim = StarshipSim()
        sim.startNewGame(preserveRotDamper: false)
        // Fire torpedo drains 4 energy (applied on next tick's energy pass)
        var inputs = CombatInputs()
        inputs.fire = true
        sim.step(inputs: inputs)
        sim.step(inputs: CombatInputs())
        XCTAssertLessThan(sim.energy, StarshipSim.maxEnergy)
        XCTAssertTrue(sim.starshipTorpedoes.contains { $0.active })

        // Launch port escape capsule triggers 63-tick countdown and eventually finishes command
        var eject = CombatInputs()
        eject.launchPort = true
        sim.step(inputs: eject)
        XCTAssertTrue(sim.escapeCapsuleLaunched)

        for _ in 0..<180 {
            if sim.commandFinished { break }
            sim.step(inputs: CombatInputs())
        }
        XCTAssertTrue(sim.commandFinished)
        XCTAssertNotNil(sim.pendingDebrief)
        XCTAssertTrue(sim.pendingDebrief?.escapeCapsuleLaunched ?? false)
    }

    func testSessionDefaultsToMode4AndTraceRuns() {
        let s = Session(recordsURL: nil, persistDefaults: false)
        XCTAssertFalse(s.hiresMode)
        XCTAssertEqual(s.screen, .frontiersTitle)
        XCTAssertTrue(s.sim.rotDamper)

        let trace = Trace.run(frames: 400)
        XCTAssertTrue(trace.contains("scr=playing"))
        XCTAssertTrue(trace.contains("debrief"))

        let bbc = BBCRenderer()
        bbc.render(s)
        let px = bbc.present(scanlines: true, phosphor: .classic)
        XCTAssertEqual(px.count, BBCRenderer.outWidth * BBCRenderer.outHeight)
        XCTAssertTrue(px.contains { $0 != 0 })
    }

    func testAudioSynthProducesValidWavs() {
        for b in 0..<SoundSynth.engineBands {
            XCTAssertGreaterThan(SoundSynth.wav(SoundSynth.engineBBC(band: b)).count, 44)
            XCTAssertGreaterThan(SoundSynth.wav(SoundSynth.engineHiRes(band: b)).count, 44)
        }
        XCTAssertGreaterThan(SoundSynth.wav(SoundSynth.starshipTorpedo(hires: false)).count, 44)
        XCTAssertGreaterThan(SoundSynth.wav(SoundSynth.enemyExplosion(hires: true)).count, 44)
    }

    func testEnemyRotationDoesNotMirrorOrFlicker() {
        for (rot, expectedRightSide) in [(UInt8(0x85), false), (UInt8(0x7B), true)] {
            var p = Math6502.RotationParams()
            p.rotMag = 5
            p.eorMask = rot >= 0x80 ? 0x00 : 0xFF
            p.cosine = Math6502.starshipRotationCosineTable[5]
            p.sineMag = Math6502.starshipRotationSineTable[5]

            var xf: UInt8 = 0, xp: UInt8 = 0x80, xs: UInt8 = 0x7F
            var yf: UInt8 = 0, yp: UInt8 = 0x80, ys: UInt8 = 0x6F
            var prevDx = 0.0
            for _ in 0..<8 {
                Math6502.updateEnemyPosition24(
                    prevXFrac: xf, prevXPix: xp, prevXScr: xs,
                    prevYFrac: yf, prevYPix: yp, prevYScr: ys,
                    xFrac: &xf, xPix: &xp, xScr: &xs,
                    yFrac: &yf, yPix: &yp, yScr: &ys,
                    starshipRotation: rot,
                    params: p
                )
                let dx = Double((Int(xs) << 8) + Int(xp) - 0x7F80) / 256.0
                let dy = Double((Int(ys) << 8) + Int(yp) - 0x7F80) / 256.0
                let radius = sqrt(dx * dx + dy * dy)
                XCTAssertGreaterThan(radius, 15.5)
                XCTAssertLessThan(radius, 16.5)
                if expectedRightSide {
                    XCTAssertGreaterThan(dx, prevDx)
                } else {
                    XCTAssertLessThan(dx, prevDx)
                }
                prevDx = dx
            }
        }

        // End-to-end StarshipSim check: turning right moves an ahead enemy steadily left on radar without flipping sign
        for (dir, expectLeftOnRadar) in [(1, true), (-1, false)] {
            let sim = StarshipSim()
            sim.startNewGame(preserveRotDamper: false)
            sim.velHigh = 0
            sim.velLow = 0
            for i in 0..<8 {
                sim.enemies[i].xScr = 0x40; sim.enemies[i].yScr = 0x40
                sim.enemies[i].velocity = 0; sim.enemies[i].onScreen = false
            }
            sim.enemies[0].xScr = 0x7F; sim.enemies[0].xPix = 0x80; sim.enemies[0].xFrac = 0
            sim.enemies[0].yScr = 0x6F; sim.enemies[0].yPix = 0x80; sim.enemies[0].yFrac = 0

            var inputs = CombatInputs()
            inputs.rotate = dir
            var lastX = Int(sim.enemies[0].xScr) << 8 | Int(sim.enemies[0].xPix)
            for _ in 0..<6 {
                sim.step(inputs: inputs)
                let curX = Int(sim.enemies[0].xScr) << 8 | Int(sim.enemies[0].xPix)
                if expectLeftOnRadar {
                    XCTAssertLessThanOrEqual(curX, lastX)
                    XCTAssertLessThan(sim.enemies[0].xScr, 0x80)
                } else {
                    XCTAssertGreaterThanOrEqual(curX, lastX)
                    XCTAssertGreaterThanOrEqual(sim.enemies[0].xScr, 0x7F)
                }
                lastX = curX
            }
        }
    }
}
