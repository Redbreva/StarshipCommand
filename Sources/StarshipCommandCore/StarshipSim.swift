// Complete Starship Command 2022 simulation: starship kinematics, dampers, energy economy,
// shields/scanners/auto-changeover, scanner failure static, starfield, starship/enemy torpedoes,
// escape capsules, collisions, particle+arc explosions, and BCD scoring.

import Foundation

public struct StarPoint: Sendable {
    public var xFrac: UInt8
    public var xPix: UInt8
    public var yFrac: UInt8
    public var yPix: UInt8
}

public struct StarshipTorpedo: Sendable {
    public var ttl: UInt8 = 0
    public var headXFrac: UInt8 = 0
    public var headXPix: UInt8 = 0
    public var headYFrac: UInt8 = 0
    public var headYPix: UInt8 = 0
    public var tailXFrac: UInt8 = 0
    public var tailXPix: UInt8 = 0
    public var tailYFrac: UInt8 = 0
    public var tailYPix: UInt8 = 0
    public var active: Bool { ttl > 0 }

    public init(ttl: UInt8 = 0, headXFrac: UInt8 = 0, headXPix: UInt8 = 0, headYFrac: UInt8 = 0, headYPix: UInt8 = 0,
                tailXFrac: UInt8 = 0, tailXPix: UInt8 = 0, tailYFrac: UInt8 = 0, tailYPix: UInt8 = 0) {
        self.ttl = ttl; self.headXFrac = headXFrac; self.headXPix = headXPix; self.headYFrac = headYFrac; self.headYPix = headYPix
        self.tailXFrac = tailXFrac; self.tailXPix = tailXPix; self.tailYFrac = tailYFrac; self.tailYPix = tailYPix
    }
}

public struct EnemyTorpedo: Sendable {
    public var ttl: UInt8 = 0
    public var xFrac: UInt8 = 0
    public var xPix: UInt8 = 0
    public var yFrac: UInt8 = 0
    public var yPix: UInt8 = 0
    public var angle: UInt8 = 0
    public var active: Bool { ttl > 0 }

    public init(ttl: UInt8 = 0, xFrac: UInt8 = 0, xPix: UInt8 = 0, yFrac: UInt8 = 0, yPix: UInt8 = 0, angle: UInt8 = 0) {
        self.ttl = ttl; self.xFrac = xFrac; self.xPix = xPix; self.yFrac = yFrac; self.yPix = yPix; self.angle = angle
    }
}

public struct EnemyExplosionPiece: Sendable {
    public var age: UInt8 = 0      // top 2 bits = size (0x00:2x2, 0x40:2x1, 0x80/0xC0:1x1)
    public var radiusAndRate: UInt8 = 0 // 0 = dead; radius = value >> 2; rate = value & 3

    public init(age: UInt8 = 0, radiusAndRate: UInt8 = 0) {
        self.age = age; self.radiusAndRate = radiusAndRate
    }
}

public struct StarshipExplosionPiece: Sendable {
    public var age: UInt8 = 0
    public var flags: UInt8 = 0    // bit 7 = segment; bits 0..2 = rate; bits 0..4 = seg angle
    public var radius: UInt8 = 0
}

public struct CombatInputs: Sendable {
    public var rotate: Int = 0         // -1 left, 0 none, +1 right
    public var thrust: Int = 0         // -1 brake, 0 none, +1 thrust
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

public enum ShieldMode: String, Sendable {
    case auto = "AUTO"
    case on = "ON"
    case off = "OFF"
}

public enum SimSoundEvent: Equatable, Sendable {
    case starshipTorpedo
    case enemyTorpedo
    case enemyHit
    case starshipHit
    case enemyExploded
    case enemyCollision
    case lowEnergyBeep
    case escapeCapsuleBeep(countdown: Int)
    case starshipExplosionStep(volume: Int, pitch: Int)
}

public final class StarshipSim {
    public static let maxEnergy = 0x0C80 // 3200 (4 bars * 50 * 16)
    public static let enemyExplosionDuration: UInt8 = 37
    public static let starshipExplosionDuration: UInt8 = 80

    private static let enemyPieceAgeRates: [UInt8] = [15, 17, 19, 21]
    private static let starshipPieceAgeRates: [UInt8] = [5, 6, 7, 8, 9, 10, 11, 12]

    // 10-entry scoring table (lines 6348–6360), decimal equivalents of BCD values
    private static let scoresTable: [Int] = [
        8, 12,   // starship torpedo (class 0, class 1)
        3, 4,    // enemy torpedo
        70, 90,  // escape capsule
        3, 4,    // enemy-enemy collision
        2, 3     // starship collision
    ]

    public var rng = Rng6502()
    public var difficulty = CommandDifficulty()

    // Career / command progression
    public var commandNumber = 0
    public var starshipType = 0
    public var enemyPairIndex = 0 // 0 -> (0,1), 1 -> (2,3), 2 -> (4,5)
    public var totalScore = 0
    public var previousTotalScore = 0

    // Starship state
    public var velHigh: UInt8 = 4
    public var velLow: UInt8 = 0
    public var rotation: UInt8 = 0x80 // $7B..$85 (-5..+5)
    public var rotationFraction: UInt8 = 0x80
    public var angleFraction: UInt8 = 0x80
    public var angleDelta: UInt8 = 0

    public var rotDamper: Bool = true
    public var velDamper: Bool = false

    public var energy: Int = StarshipSim.maxEnergy
    public var shieldsActive: Bool = false
    public var automaticShields: Bool = true
    public var shieldsActiveBeforeFailure: Bool = false
    public var scannerFailureDuration: UInt8 = 0

    public var torpedoCooldown: UInt8 = 0
    public var torpedoBurstCounter: UInt8 = 4
    public var starshipDestroyed: Bool = false
    public var starshipHasExploded: Bool = false
    public var starshipExplosionCountdown: UInt8 = 80

    // Escape capsule
    public var escapeCapsuleLaunched: Bool = false
    public var escapeCapsuleDestroyed: Bool = false
    public var selfDestructCountdown: UInt8 = 0
    public var escapeCapsuleOnScreen: Bool = false
    public var escapeCapsuleXFrac: UInt8 = 0
    public var escapeCapsuleXPix: UInt8 = 0x7F
    public var escapeCapsuleYFrac: UInt8 = 0
    public var escapeCapsuleYPix: UInt8 = 0x7F
    public var escapeCapsuleDir: UInt8 = 0

    // World entities
    public var stars: [StarPoint] = []
    public var enemies: [EnemyShip] = []
    public var enemyCacheA: [[EnemyArc]] = []
    public var enemyCacheB: [[EnemyArc]] = []
    public var starshipTorpedoes: [StarshipTorpedo] = Array(repeating: StarshipTorpedo(), count: 12)
    public var enemyTorpedoes: [EnemyTorpedo] = Array(repeating: EnemyTorpedo(), count: 24)
    public var enemyExplosions: [[EnemyExplosionPiece]] = Array(repeating: [], count: 8)
    public var starshipExplosionPieces: [StarshipExplosionPiece] = []

    // Options
    public var starshipLargeTorpedoes: Bool = false
    public var enemyLargeTorpedoes: Bool = true

    // Timers & transient per-tick flags
    private var enemyRegenTimer: Int = 0
    private var starshipRegenTimer: Int = 3
    private var energyFlashCounter: Int = 0
    public private(set) var energyLabelInverted: Bool = false
    private var pendingDamage: Int = 0
    private var enemyOtherCollisionDamage: UInt8 = 20
    private var enemyTorpedoTTL: UInt8 = 30
    private var howDamaged: Int = 0 // -1 collision, 0 torpedo/other, 1 enemy torpedo, 2 capsule

    public private(set) var commandFinished = false
    public private(set) var pendingDebrief: CommandDebrief? = nil
    public private(set) var tickEvents: [SimSoundEvent] = []
    public private(set) var rumbleIntensity: Float = 0

    public var shieldMode: ShieldMode {
        if automaticShields { return .auto }
        return shieldsActive ? .on : .off
    }

    public var energyDiv16: Int { min(max(energy >> 4, 0), 200) }
    public var isLowEnergyFlash: Bool { energyDiv16 < 0x32 }
    public var isLowEnergyBeep: Bool { energyDiv16 < 0x19 }

    public var enginePitchAndVolume: (pitch: Int, volume: Int) {
        if starshipHasExploded || (escapeCapsuleLaunched && !escapeCapsuleDestroyed) || isLowEnergyBeep {
            return (0, 0)
        }
        let rotMag = Int(rotation >= 0x80 ? rotation - 0x80 : 0x80 - rotation)
        let carry = UInt16(velLow) + 0x40
        let vHigh = Int(velHigh) + (carry > 0xFF ? 1 : 0)
        let vLowShift = Int(UInt8(carry & 0xFF) >> 7)
        let pitch = (vHigh << 1) + vLowShift + rotMag
        if pitch == 0 { return (0, 0) }
        let vol = min(pitch + 2, 12)
        return (pitch, vol)
    }

    public init() {}

    public func startNewGame(preserveRotDamper: Bool) {
        totalScore = 0
        previousTotalScore = 0
        commandNumber = 0
        starshipType = -1
        enemyPairIndex = -1
        if !preserveRotDamper {
            rotDamper = true
        }
        velDamper = false
        prepareNextCommand()
    }

    public func prepareNextCommand() {
        previousTotalScore = totalScore
        commandNumber += 1
        starshipType = (starshipType + 1) % ShipData.starships.count
        enemyPairIndex = (enemyPairIndex + 1) % 3
        difficulty.advance(toCommand: commandNumber)

        let idxA = enemyPairIndex * 2
        let idxB = idxA + 1
        enemyCacheA = EnemyData.allExpanded[idxA]
        enemyCacheB = EnemyData.allExpanded[idxB]

        starshipHasExploded = false
        starshipDestroyed = false
        starshipExplosionCountdown = Self.starshipExplosionDuration
        escapeCapsuleLaunched = false
        escapeCapsuleDestroyed = false
        escapeCapsuleOnScreen = false
        selfDestructCountdown = 0

        velHigh = 4
        velLow = 0
        rotation = 0x80
        rotationFraction = 0x80
        angleFraction = 0x80
        angleDelta = 0

        energy = Self.maxEnergy
        pendingDamage = 0
        scannerFailureDuration = 0
        shieldsActive = false
        automaticShields = true
        shieldsActiveBeforeFailure = false
        energyFlashCounter = 0
        energyLabelInverted = false

        torpedoCooldown = 0
        torpedoBurstCounter = 4
        enemyRegenTimer = 0
        starshipRegenTimer = 3
        commandFinished = false
        pendingDebrief = nil

        starshipTorpedoes = Array(repeating: StarshipTorpedo(), count: 12)
        enemyTorpedoes = Array(repeating: EnemyTorpedo(), count: 24)
        enemyExplosions = Array(repeating: [], count: 8)
        initStarshipExplosionPieces()

        // Stars
        stars = (0..<difficulty.maxStars).map { _ in
            rng.next()
            return StarPoint(xFrac: 0, xPix: rng.rnd1, yFrac: 0, yPix: rng.rnd2)
        }

        // Enemies
        enemies = (0..<8).map { _ in
            EnemyAI.spawn(difficulty: difficulty, rng: &rng)
        }
    }

    private func initStarshipExplosionPieces() {
        starshipExplosionPieces = (0..<64).map { _ in
            rng.next()
            let radius = rng.rnd1 & 7
            var flags = rng.rnd2 >> 1
            if (rng.rnd1 & 0x3C) == 0 {
                flags |= 0x80
            }
            let age = (rng.rnd1 & 0x1F) &+ 1
            return StarshipExplosionPiece(age: age, flags: flags, radius: radius)
        }
    }

    public func step(inputs: CombatInputs) {
        tickEvents.removeAll(keepingCapacity: true)
        rumbleIntensity = 0
        if commandFinished { return }

        let rotParams = currentRotationParams()

        // 1. Move all enemy ships by starship rotation & velocity + their own velocity
        for i in 0..<8 {
            var e = enemies[i]
            Math6502.updateEnemyPosition24(
                prevXFrac: e.xFrac, prevXPix: e.xPix, prevXScr: e.xScr,
                prevYFrac: e.yFrac, prevYPix: e.yPix, prevYScr: e.yScr,
                xFrac: &e.xFrac, xPix: &e.xPix, xScr: &e.xScr,
                yFrac: &e.yFrac, yPix: &e.yPix, yScr: &e.yScr,
                starshipRotation: rotation,
                params: rotParams
            )
            e.angle = e.angle &+ angleDelta

            if e.velocity > 0 {
                let a5 = Int(e.angle >> 3)
                let sByte = Math6502.sine(a5)
                let cByte = Math6502.cosine(a5)

                // 5-bit multiply of 6-bit signed sine/cos by enemy velocity
                let dx = mul5Bit(sByte, e.velocity)
                let (xf, cx1) = e.xFrac.addingReportingOverflow(dx.frac)
                e.xFrac = xf
                let (xp1, cx2) = e.xPix.addingReportingOverflow(dx.pix &+ (cx1 ? 1 : 0))
                e.xPix = xp1
                if cx2 { e.xScr &+= 1 }
                if sByte != 0 && (sByte & 0x80) != 0 {
                    // Wait: lines 2134–2140 check `ldy temp3` (post-shifted sine)! Wait: `temp3` was shifted right 5 times!
                    // Actually signed 8-bit sine in 6502: when sByte >= 0x80 (negative), subtracting velocity*32/32 adjusts sign!
                    let (xp2, bx) = e.xPix.subtractingReportingOverflow(e.velocity)
                    e.xPix = xp2
                    if bx { e.xScr &-= 1 }
                }

                let dy = mul5Bit(cByte, e.velocity)
                let (yf, cy1) = e.yFrac.addingReportingOverflow(dy.frac)
                e.yFrac = yf
                let (yp1, cy2) = e.yPix.addingReportingOverflow(dy.pix &+ (cy1 ? 1 : 0))
                e.yPix = yp1
                if cy2 { e.yScr &+= 1 }
                if cByte != 0 && (cByte & 0x80) != 0 {
                    let (yp2, by) = e.yPix.subtractingReportingOverflow(e.velocity)
                    e.yPix = yp2
                    if by { e.yScr &-= 1 }
                }
            }

            e.onScreen = (e.xScr == 0x7F && e.yScr == 0x7F)
            enemies[i] = e
        }

        // 2. Starship-Enemy & Enemy-Enemy collisions
        howDamaged = -1
        checkStarshipAndEnemyCollisions()

        // 3. Enemy AI + firing
        enemyRegenTimer -= 1
        let enemyRegenNow = enemyRegenTimer < 0
        if enemyRegenNow { enemyRegenTimer = 4 }

        for i in 0..<8 {
            EnemyAI.update(
                index: i,
                enemies: &enemies,
                starshipHasExploded: starshipHasExploded,
                starshipVelHigh: velHigh,
                starshipVelLow: velLow,
                difficulty: difficulty,
                regenTickZero: enemyRegenNow,
                rng: &rng
            ) { enemy, desiredAngle5 in
                fireEnemyTorpedo(enemy: &enemy, desiredAngle5: desiredAngle5)
            }
        }

        // 4. Update enemy explosions (respawn when timer hits 0)
        for i in 0..<8 {
            if enemies[i].isExploding {
                updateEnemyExplosion(index: i)
            }
            // Snapshot previous frame coordinates for next step
            enemies[i].prevOnScreen = enemies[i].onScreen
            enemies[i].prevXPix = enemies[i].xPix
            enemies[i].prevYPix = enemies[i].yPix
            enemies[i].prevAngle = enemies[i].angle
        }

        // 5. Update stars
        for i in 0..<stars.count {
            var st = stars[i]
            Math6502.updateObjectPosition16(
                xFrac: &st.xFrac, xPix: &st.xPix,
                yFrac: &st.yFrac, yPix: &st.yPix,
                params: rotParams
            )
            stars[i] = st
        }

        // 6. Enemy cloaking
        updateEnemyCloaking()

        // 7. Starship torpedoes
        howDamaged = 0
        updateStarshipTorpedoes(rotParams: rotParams)

        // 8. Enemy torpedoes
        howDamaged = 1
        updateEnemyTorpedoes(rotParams: rotParams)

        // 9. Escape capsule & self-destruct
        howDamaged = 2
        updateEscapeCapsule(rotParams: rotParams)

        // 10. Scanner failure countdown
        if scannerFailureDuration > 0 {
            scannerFailureDuration -= 1
            if scannerFailureDuration == 0 {
                shieldsActive = shieldsActiveBeforeFailure
            }
        }

        // 11. Starship regeneration & energy/damage/explosion/player movement
        starshipRegenTimer -= 1
        var regen = 0
        if starshipRegenTimer <= 0 {
            starshipRegenTimer = 3
            regen = 12 - Int(velHigh) - (shieldsActive ? 4 : 0)
        }

        if starshipHasExploded {
            updateStarshipExplosion()
        } else {
            applyEnergyAndRegen(regen: regen)
            if !starshipHasExploded {
                handlePlayerControls(inputs)
            }
        }

        // 12. Low energy visual flash & warning beep
        if isLowEnergyFlash {
            energyFlashCounter += 1
            if energyFlashCounter >= 12 {
                energyFlashCounter = 0
                energyLabelInverted.toggle()
                if energyLabelInverted && isLowEnergyBeep && !starshipHasExploded && !(escapeCapsuleLaunched && !escapeCapsuleDestroyed) {
                    tickEvents.append(.lowEnergyBeep)
                }
            }
        } else {
            energyLabelInverted = false
            energyFlashCounter = 0
        }

        // 13. Apply starship rotation to angleDelta for next frame
        applyRotationToAngleDelta()

        // 14. Update per-tick random collision damage & enemy torpedo TTL
        rng.next()
        enemyOtherCollisionDamage = (rng.rnd1 & 0x3F) &+ 20
        let velShift = UInt8(((UInt16(velHigh) << 8 | UInt16(velLow)) >> 6) & 0xFF)
        enemyTorpedoTTL = (rng.rnd1 & 0x1F) &+ velShift &+ 0x0C
    }

    private func mul5Bit(_ sByte: UInt8, _ vel: UInt8) -> (frac: UInt8, pix: UInt8) {
        // Unsigned magnitude shift in 6502: `lsr temp3; bcc +; adc vel; ror; ror temp8` x 5
        var t = sByte
        var acc: UInt8 = 0
        var frac: UInt8 = 0
        for _ in 0..<5 {
            let bit = (t & 1) != 0
            t >>= 1
            var sum = UInt16(acc)
            if bit { sum += UInt16(vel) }
            let carry = (sum & 1) != 0
            acc = UInt8(sum >> 1)
            frac = (frac >> 1) | (carry ? 0x80 : 0)
        }
        return (frac, acc)
    }

    private func currentRotationParams() -> Math6502.RotationParams {
        var p = Math6502.RotationParams()
        let mag: Int
        if rotation >= 0x80 {
            mag = Int(rotation - 0x80)
            p.eorMask = 0xFF
        } else {
            mag = Int(0x80 - rotation)
            p.eorMask = 0x00
        }
        let clampedMag = min(max(mag, 0), 5)
        p.rotMag = clampedMag
        p.cosine = Math6502.starshipRotationCosineTable[clampedMag]
        p.sineMag = Math6502.starshipRotationSineTable[clampedMag]
        p.velHigh = velHigh
        p.velLow = velLow
        return p
    }

    private func applyRotationToAngleDelta() {
        angleDelta = 0
        let mag = Int(rotation >= 0x80 ? rotation - 0x80 : 0x80 - rotation)
        if mag == 0 { return }
        var frac = angleFraction
        if rotation >= 0x80 {
            for _ in 0..<mag {
                let (next, c) = frac.addingReportingOverflow(0x52)
                frac = next
                if c { angleDelta &-= 1 }
            }
        } else {
            for _ in 0..<mag {
                let (next, b) = frac.subtractingReportingOverflow(0x52)
                frac = next
                if b { angleDelta &+= 1 }
            }
        }
        angleFraction = frac
    }

    // MARK: - Collisions & Damage

    private func checkStarshipAndEnemyCollisions() {
        for i in 0..<8 {
            let e = enemies[i]
            if e.onScreen && (!e.isExploding || e.flagsOrExplosionTimer >= 27) {
                let canHitStarship = !starshipHasExploded || starshipExplosionCountdown >= 74
                if canHitStarship
                    && e.xPix >= 0x7F - 12 && e.xPix < 0x7F + 13
                    && e.yPix >= 0x7F - 9 && e.yPix < 0x7F + 13 {
                    if e.isExploding {
                        incurDamage(Int(e.flagsOrExplosionTimer >> 1), shieldedMultiplier: true)
                    } else {
                        let eEnergy = Int(e.energy)
                        explodeEnemy(index: i, scoreType: .starshipCollision)
                        let dmg = min(0xFF, 192 + (eEnergy >> 1))
                        incurDamage(dmg, shieldedMultiplier: true)
                    }
                }
            }

            // Enemy-enemy collisions (i vs j > i)
            if !e.onScreen || (e.isExploding && e.flagsOrExplosionTimer < 27) { continue }
            for j in (i + 1)..<8 {
                let e2 = enemies[j]
                if !e2.onScreen { continue }
                let dx = e2.xPix >= e.xPix ? e2.xPix - e.xPix : (e.xPix - e2.xPix - 1)
                if dx >= 8 { continue }
                let dy = e2.yPix >= e.yPix ? e2.yPix - e.yPix : (e.yPix - e2.yPix - 1)
                if dy >= 8 { continue }
                if e2.isExploding && e2.flagsOrExplosionTimer < 27 { continue }

                tickEvents.append(.enemyCollision)
                if !e2.isExploding {
                    if e2.energy <= 32 {
                        explodeEnemy(index: j, scoreType: .enemyCollision)
                    } else {
                        enemies[j].energy &-= 32
                    }
                    if enemies[j].isCloaked { enemies[j].type &= 3 }
                }
                if !enemies[i].isExploding {
                    if enemies[i].energy <= 32 {
                        explodeEnemy(index: i, scoreType: .enemyCollision)
                    } else {
                        enemies[i].energy &-= 32
                    }
                    if enemies[i].isCloaked { enemies[i].type &= 3 }
                }
                collideEnemyPositions(i: i, j: j, dx: dx, dy: dy)
            }
        }
    }

    private func collideEnemyPositions(i: Int, j: Int, dx: UInt8, dy: UInt8) {
        var vi = enemies[i].velocity
        var vj = enemies[j].velocity
        let ai = enemies[i].angle
        let aj = enemies[j].angle
        enemies[i].angle = aj
        enemies[j].angle = ai

        var adiff = ai &- aj
        if (adiff & 0x80) != 0 { adiff ^= 0xFF }
        let steps = Int(adiff >> 5)
        for _ in 0..<steps {
            vi >>= 1
            vj >>= 1
        }
        enemies[i].velocity = vj
        enemies[j].velocity = vi

        let useX = dx >= dy
        let largest = useX ? dx : dy
        let offset = (8 &- largest &+ 1) >> 1
        if useX {
            let hi = enemies[i].xPix >= enemies[j].xPix ? i : j
            let lo = hi == i ? j : i
            if Int(enemies[hi].xPix) + Int(offset) <= 0xFF { enemies[hi].xPix &+= offset }
            if enemies[lo].xPix >= offset { enemies[lo].xPix &-= offset }
        } else {
            let hi = enemies[i].yPix >= enemies[j].yPix ? i : j
            let lo = hi == i ? j : i
            if Int(enemies[hi].yPix) + Int(offset) <= 0xFF { enemies[hi].yPix &+= offset }
            if enemies[lo].yPix >= offset { enemies[lo].yPix &-= offset }
        }
    }

    private enum ScoreCause: Int {
        case starshipTorpedo = 0
        case enemyTorpedo = 2
        case escapeCapsule = 4
        case enemyCollision = 6
        case starshipCollision = 8
    }

    private func explodeEnemy(index: Int, scoreType: ScoreCause) {
        let isSecondClass = enemies[index].baseClass == 1 || enemies[index].isCloaked
        enemies[index].energy = 0
        enemies[index].flagsOrExplosionTimer = Self.enemyExplosionDuration

        var maxSlot = 0
        for e in enemies where e.explosionSlot > maxSlot { maxSlot = e.explosionSlot }
        let slot = min(maxSlot + 1, 8)
        enemies[index].explosionSlot = slot

        var pieces: [EnemyExplosionPiece] = []
        pieces.reserveCapacity(32)
        for _ in 0..<32 {
            rng.next()
            let r = (rng.rnd1 & 0x3F) &+ 0x68
            let a = rng.rnd2 & 0x3F
            pieces.append(EnemyExplosionPiece(age: a, radiusAndRate: r))
        }
        enemyExplosions[slot - 1] = pieces

        let pts = Self.scoresTable[scoreType.rawValue + (isSecondClass ? 1 : 0)]
        totalScore += pts
        tickEvents.append(.enemyExploded)
        rumbleIntensity = max(rumbleIntensity, 0.45)
    }

    private func updateEnemyExplosion(index: Int) {
        let slot = enemies[index].explosionSlot
        if slot >= 1 && slot <= 8 && enemies[index].prevOnScreen {
            let createNew = enemies[index].flagsOrExplosionTimer >= 27
            for pIdx in 0..<enemyExplosions[slot - 1].count {
                var p = enemyExplosions[slot - 1][pIdx]
                if p.radiusAndRate == 0 { continue }
                let rateIdx = Int(p.radiusAndRate & 3)
                let ageDelta = Self.enemyPieceAgeRates[rateIdx]
                let (newAge, overflow) = p.age.addingReportingOverflow(ageDelta)
                if overflow {
                    if createNew {
                        rng.next()
                        p.age = 1
                        p.radiusAndRate = (rng.rnd2 >> 1) & 0x3F
                    } else {
                        p.age = 0
                        p.radiusAndRate = 0
                    }
                } else {
                    p.age = newAge
                    p.radiusAndRate = p.radiusAndRate &+ UInt8((rateIdx + 1) << 2)
                }
                enemyExplosions[slot - 1][pIdx] = p
            }
        }
        if enemies[index].flagsOrExplosionTimer > 0 {
            enemies[index].flagsOrExplosionTimer -= 1
        }
        if enemies[index].flagsOrExplosionTimer == 0 {
            if difficulty.desiredIntactVelocity < 24 {
                difficulty.desiredIntactVelocity += 1
            }
            enemies[index] = EnemyAI.spawn(difficulty: difficulty, rng: &rng)
        }
    }

    private func incurDamage(_ amount: Int, shieldedMultiplier: Bool) {
        let mult = (shieldedMultiplier && !shieldsActive) ? 4 : 1
        let total = amount * mult
        pendingDamage += total

        if shieldedMultiplier {
            // Check scanner failure (`handle_scanner_failure`, lines 6778–6805)
            if total >= 0x3C && scannerFailureDuration == 0 {
                rng.next()
                if (rng.rnd2 & 0x6C) == 0 {
                    shieldsActiveBeforeFailure = shieldsActive
                    shieldsActive = true // shields act active/hidden during static
                    scannerFailureDuration = rng.rnd1 | 0x42
                }
            }
            rumbleIntensity = max(rumbleIntensity, shieldsActive ? 0.35 : 0.75)
        }
    }

    private func applyEnergyAndRegen(regen: Int) {
        let newEnergy = energy - pendingDamage + regen
        pendingDamage = 0
        if newEnergy < 0 {
            energy = 0
            explodeStarship()
            return
        }
        energy = min(newEnergy, Self.maxEnergy)
        starshipDestroyed = energyDiv16 < 4
    }

    private func explodeStarship() {
        starshipHasExploded = true
        starshipExplosionCountdown = Self.starshipExplosionDuration
        rng.rnd1 |= 0x10
        shieldsActiveBeforeFailure = shieldsActive
        shieldsActive = true
        scannerFailureDuration = rng.rnd1 | 0x42
        rumbleIntensity = 1.0
    }

    private func updateStarshipExplosion() {
        starshipExplosionCountdown -= 1
        if starshipExplosionCountdown == 0 {
            finishCommand()
            return
        }
        for i in 0..<starshipExplosionPieces.count {
            var p = starshipExplosionPieces[i]
            if p.age == 0 { continue }
            let rateIdx = Int(p.flags & 7)
            let (newAge, overflow) = p.age.addingReportingOverflow(Self.starshipPieceAgeRates[rateIdx])
            if overflow {
                p.age = 0
            } else {
                p.age = newAge
                p.radius = p.radius &+ UInt8(rateIdx + 1)
            }
            starshipExplosionPieces[i] = p
        }

        if starshipExplosionCountdown >= 17 {
            let x = Int(starshipExplosionCountdown - 17)
            var pitch = x << 1
            if pitch >= 0x56 {
                pitch = ((pitch - 0x40) << 2) & 0xFF
            }
            let vol = min(x >> 1, 15)
            tickEvents.append(.starshipExplosionStep(volume: vol, pitch: pitch))
        }
        if escapeCapsuleLaunched && !escapeCapsuleDestroyed {
            tickEvents.append(.escapeCapsuleBeep(countdown: Int(selfDestructCountdown)))
        }
    }

    // MARK: - Player Controls & Torpedoes & Escape Capsule

    private func handlePlayerControls(_ inputs: CombatInputs) {
        if torpedoCooldown > 0 {
            torpedoCooldown -= 1
        } else {
            torpedoBurstCounter = 4
        }

        // Escape capsule launch takes priority
        if !escapeCapsuleLaunched {
            if inputs.launchStarboard {
                launchEscapeCapsule(direction: 0x40)
                return
            } else if inputs.launchPort {
                launchEscapeCapsule(direction: 0xC0)
                return
            }
        }

        if escapeCapsuleLaunched { return }

        if let rd = inputs.rotDamperOn { rotDamper = rd }
        if let vd = inputs.velDamperOn { velDamper = vd }

        if inputs.shieldsAuto {
            automaticShields = true
        } else if inputs.shieldsOn {
            automaticShields = false
            if scannerFailureDuration > 0 { shieldsActiveBeforeFailure = true }
            else { shieldsActive = true }
        } else if inputs.shieldsOff {
            automaticShields = false
            if scannerFailureDuration > 0 { shieldsActiveBeforeFailure = false }
            else { shieldsActive = false }
        }

        if !starshipDestroyed {
            // Thrust / Brake
            if inputs.thrust > 0 {
                let (nl, c) = velLow.addingReportingOverflow(0x40)
                velLow = nl
                if c { velHigh &+= 1 }
                if velHigh >= 4 {
                    velHigh = 4
                    velLow = 0
                } else {
                    incurDamage(4, shieldedMultiplier: false)
                }
            } else if inputs.thrust < 0 || velDamper {
                let decel: UInt8 = inputs.thrust < 0 ? 0x40 : 0x20
                let (nl, b) = velLow.subtractingReportingOverflow(decel)
                velLow = nl
                if b {
                    if velHigh == 0 {
                        velLow = 0
                    } else {
                        velHigh -= 1
                        incurDamage(4, shieldedMultiplier: false)
                    }
                } else {
                    incurDamage(4, shieldedMultiplier: false)
                }
            }

            // Rotation
            if inputs.rotate != 0 {
                adjustStarshipRotation(clockwise: inputs.rotate > 0, amount: 0xF0)
            } else if rotDamper && rotation != 0x80 {
                adjustStarshipRotation(clockwise: rotation < 0x80, amount: 0x40)
            }

            // Fire torpedoes
            if inputs.fire && torpedoCooldown == 0 {
                torpedoBurstCounter -= 1
                if torpedoBurstCounter == 0 {
                    torpedoBurstCounter = 4
                    torpedoCooldown = 2
                } else {
                    torpedoCooldown = 1
                }
                if fireStarshipTorpedo() {
                    incurDamage(4, shieldedMultiplier: false)
                }
            }
        }

        // Auto-changeover shields
        if automaticShields && scannerFailureDuration == 0 {
            let anyEnemyOnScreen = enemies.contains { $0.onScreen }
            shieldsActive = anyEnemyOnScreen
        }
    }

    private func adjustStarshipRotation(clockwise: Bool, amount: UInt8) {
        if clockwise {
            let (nf, c) = rotationFraction.addingReportingOverflow(amount)
            rotationFraction = nf
            if c {
                if rotation == 0x85 {
                    rotationFraction = 0xFF
                    return
                }
                rotation &+= 1
            }
        } else {
            let (nf, b) = rotationFraction.subtractingReportingOverflow(amount)
            rotationFraction = nf
            if b {
                if rotation == 0x7B {
                    rotationFraction = 0
                    return
                }
                rotation &-= 1
            }
        }
        incurDamage(4, shieldedMultiplier: false)
    }

    @discardableResult
    private func fireStarshipTorpedo() -> Bool {
        guard let idx = starshipTorpedoes.firstIndex(where: { !$0.active }) else { return false }
        var t = StarshipTorpedo(
            ttl: 15,
            headXFrac: 0x7F, headXPix: 0x7F, headYFrac: 0x80, headYPix: 0x75,
            tailXFrac: 0x7F, tailXPix: 0x7F, tailYFrac: 0x90, tailYPix: 0x77
        )
        tickEvents.append(.starshipTorpedo)
        if checkTorpedoHitEnemies(x: t.headXPix, y: t.headYPix, damageByTorpedo: true) {
            t.ttl = 1
        }
        starshipTorpedoes[idx] = t
        return true
    }

    private func updateStarshipTorpedoes(rotParams: Math6502.RotationParams) {
        for i in 0..<starshipTorpedoes.count {
            if !starshipTorpedoes[i].active { continue }
            starshipTorpedoes[i].ttl -= 1
            if starshipTorpedoes[i].ttl == 0 { continue }

            var t = starshipTorpedoes[i]
            Math6502.updateObjectPosition16(
                xFrac: &t.headXFrac, xPix: &t.headXPix,
                yFrac: &t.headYFrac, yPix: &t.headYPix,
                params: rotParams
            )
            Math6502.updateObjectPosition16(
                xFrac: &t.tailXFrac, xPix: &t.tailXPix,
                yFrac: &t.tailYFrac, yPix: &t.tailYPix,
                params: rotParams
            )

            // Advance head and tail by 4 * (head - tail)
            let dx16 = (Int(t.headXPix) << 8 | Int(t.headXFrac)) - (Int(t.tailXPix) << 8 | Int(t.tailXFrac))
            let dy16 = (Int(t.headYPix) << 8 | Int(t.headYFrac)) - (Int(t.tailYPix) << 8 | Int(t.tailYFrac))
            let stepX = (dx16 << 2) & 0xFFFF
            let stepY = (dy16 << 2) & 0xFFFF
            let sxPix = UInt8((stepX >> 8) & 0xFF), sxFrac = UInt8(stepX & 0xFF)
            let syPix = UInt8((stepY >> 8) & 0xFF), syFrac = UInt8(stepY & 0xFF)

            func advance(_ xf: inout UInt8, _ xp: inout UInt8, _ yf: inout UInt8, _ yp: inout UInt8) {
                let (nxf, cx) = xf.addingReportingOverflow(sxFrac)
                xf = nxf
                xp = xp &+ sxPix &+ (cx ? 1 : 0)
                let (nyf, cy) = yf.addingReportingOverflow(syFrac)
                yf = nyf
                yp = yp &+ syPix &+ (cy ? 1 : 0)
            }
            advance(&t.headXFrac, &t.headXPix, &t.headYFrac, &t.headYPix)
            advance(&t.tailXFrac, &t.tailXPix, &t.tailYFrac, &t.tailYPix)

            if checkTorpedoHitEnemies(x: t.headXPix, y: t.headYPix, damageByTorpedo: true) {
                t.ttl = 1
            }
            starshipTorpedoes[i] = t
        }
    }

    private func fireEnemyTorpedo(enemy: inout EnemyShip, desiredAngle5: UInt8) {
        if (enemy.firingCooldown & 0x0F) != 0 { return }
        if (enemy.angle >> 3) != desiredAngle5 { return }
        guard let firstSlot = enemyTorpedoes.firstIndex(where: { !$0.active }) else { return }

        let maxCd = enemy.firingCooldown >> 4
        enemy.firingCooldown = enemy.firingCooldown &+ maxCd

        let a5 = Int(enemy.angle >> 3)
        let sx = Math6502.sine(a5)
        let cy = Math6502.cosine(a5)
        let baseX = enemy.xPix &+ sx
        let baseY = enemy.yPix &+ cy

        let isCluster = (enemy.flagsOrExplosionTimer & 0x10) != 0
        if !isCluster {
            enemyTorpedoes[firstSlot] = EnemyTorpedo(ttl: enemyTorpedoTTL, xFrac: 0, xPix: baseX, yFrac: 0, yPix: baseY, angle: enemy.angle)
            tickEvents.append(.enemyTorpedo)
            return
        }

        // 3-torpedo cluster (lines 5572–5637)
        let offsets: [(UInt8, UInt8)] = [
            (baseX, baseY),
            (baseX &- 2, baseY &- 2),
            (baseX &+ 1, baseY &- 3)
        ]
        var searchStart = firstSlot
        for (ox, oy) in offsets {
            guard let slot = (searchStart..<enemyTorpedoes.count).first(where: { !enemyTorpedoes[$0].active }) else { break }
            enemyTorpedoes[slot] = EnemyTorpedo(ttl: enemyTorpedoTTL, xFrac: 0, xPix: ox, yFrac: 0, yPix: oy, angle: enemy.angle)
            tickEvents.append(.enemyTorpedo)
            searchStart = slot + 1
        }
    }

    private func updateEnemyTorpedoes(rotParams: Math6502.RotationParams) {
        for i in 0..<enemyTorpedoes.count {
            if !enemyTorpedoes[i].active { continue }
            enemyTorpedoes[i].ttl -= 1
            if enemyTorpedoes[i].ttl == 0 { continue }

            var t = enemyTorpedoes[i]
            let oldX = t.xPix
            let oldY = t.yPix
            Math6502.updateObjectPosition16(
                xFrac: &t.xFrac, xPix: &t.xPix,
                yFrac: &t.yFrac, yPix: &t.yPix,
                params: rotParams
            )
            t.angle = t.angle &+ angleDelta
            let a5 = Int(t.angle >> 3)
            t.yPix = t.yPix &+ Math6502.cosine(a5)
            let dy = t.yPix >= oldY ? t.yPix - oldY : (oldY - t.yPix - 1)
            if dy >= 0x40 {
                enemyTorpedoes[i].ttl = 0
                continue
            }
            t.xPix = t.xPix &+ Math6502.sine(a5)
            let dx = t.xPix >= oldX ? t.xPix - oldX : (oldX - t.xPix - 1)
            if dx >= 0x40 {
                enemyTorpedoes[i].ttl = 0
                continue
            }

            if t.xPix >= 0x7F - 7 && t.xPix < 0x7F + 7 && t.yPix >= 0x7F - 5 && t.yPix < 0x7F + 7 {
                if !starshipHasExploded { tickEvents.append(.starshipHit) }
                incurDamage(16, shieldedMultiplier: true)
                t.ttl = 1
            } else if checkTorpedoHitEnemies(x: t.xPix, y: t.yPix, damageByTorpedo: false) {
                t.ttl = 1
            }
            enemyTorpedoes[i] = t
        }
    }

    private func checkTorpedoHitEnemies(x: UInt8, y: UInt8, damageByTorpedo: Bool) -> Bool {
        for i in 0..<8 {
            let e = enemies[i]
            if !e.onScreen { continue }
            let dx = e.xPix >= x ? e.xPix - x : (x - e.xPix - 1)
            if dx >= 5 { continue }
            let dy = e.yPix >= y ? e.yPix - y : (y - e.yPix - 1)
            if dy >= 5 { continue }

            if e.isExploding {
                if e.flagsOrExplosionTimer >= 27 { return true }
                continue
            }

            tickEvents.append(.enemyHit)
            enemies[i].tempFlags = (enemies[i].tempFlags & 0xF0) | ((enemies[i].tempFlags &+ 1) & 0x0F)
            let dmg: UInt8 = damageByTorpedo ? 16 : enemyOtherCollisionDamage
            let cause: ScoreCause = howDamaged == 0 ? .starshipTorpedo : (howDamaged == 1 ? .enemyTorpedo : .escapeCapsule)
            if enemies[i].energy <= dmg {
                explodeEnemy(index: i, scoreType: cause)
            } else {
                enemies[i].energy &-= dmg
                if enemies[i].isCloaked && enemies[i].energy < 0x40 {
                    enemies[i].type &= 3
                }
            }
            return true
        }
        return false
    }

    private func updateEnemyCloaking() {
        for i in 0..<8 {
            var e = enemies[i]
            if e.isExploding { continue }
            if !e.onScreen {
                if e.isCloaked { e.type &= 3 }
            } else if e.baseClass == 1 {
                if e.energy < 0x40 {
                    if e.isCloaked { e.type &= 3 }
                } else if !e.isCloaked {
                    rng.next()
                    if (rng.rnd2 & 0x3F) == 0 {
                        e.type |= 4
                    }
                }
            }
            enemies[i] = e
        }
    }

    private func launchEscapeCapsule(direction: UInt8) {
        escapeCapsuleLaunched = true
        escapeCapsuleDir = direction
        selfDestructCountdown = 0x3F
        escapeCapsuleXPix = 0x7F
        escapeCapsuleYPix = 0x7F
        escapeCapsuleXFrac = 0
        escapeCapsuleYFrac = 0
        escapeCapsuleOnScreen = true
        updateEscapeCapsuleMotion(rotParams: currentRotationParams())
    }

    private func updateEscapeCapsule(rotParams: Math6502.RotationParams) {
        guard escapeCapsuleLaunched else { return }
        if selfDestructCountdown > 0 {
            selfDestructCountdown -= 1
            if !starshipHasExploded && !escapeCapsuleDestroyed {
                tickEvents.append(.escapeCapsuleBeep(countdown: Int(selfDestructCountdown)))
            }
            if selfDestructCountdown == 0 {
                pendingDamage += 0x4000
            }
        }
        if escapeCapsuleOnScreen {
            updateEscapeCapsuleMotion(rotParams: rotParams)
        }
    }

    private func updateEscapeCapsuleMotion(rotParams: Math6502.RotationParams) {
        let oldX = escapeCapsuleXPix
        let oldY = escapeCapsuleYPix
        Math6502.updateObjectPosition16(
            xFrac: &escapeCapsuleXFrac, xPix: &escapeCapsuleXPix,
            yFrac: &escapeCapsuleYFrac, yPix: &escapeCapsuleYPix,
            params: rotParams
        )
        escapeCapsuleDir = escapeCapsuleDir &+ angleDelta
        let a5 = Int(escapeCapsuleDir >> 3)
        escapeCapsuleXPix = escapeCapsuleXPix &+ Math6502.sine(a5)
        escapeCapsuleYPix = escapeCapsuleYPix &+ Math6502.cosine(a5)

        let dy = escapeCapsuleYPix >= oldY ? escapeCapsuleYPix - oldY : (oldY - escapeCapsuleYPix - 1)
        let dx = escapeCapsuleXPix >= oldX ? escapeCapsuleXPix - oldX : (oldX - escapeCapsuleXPix - 1)
        if dy >= 0x40 || dx >= 0x40 {
            escapeCapsuleOnScreen = false
            return
        }
        if checkTorpedoHitEnemies(x: escapeCapsuleXPix, y: escapeCapsuleYPix, damageByTorpedo: false) {
            escapeCapsuleDestroyed = true
            escapeCapsuleOnScreen = false
        }
    }

    private func finishCommand() {
        // Re-seed RNG from enemy 0 coords (lines 8547–8556)
        rng.rnd2 = enemies.first?.xFrac ?? rng.rnd2
        rng.rnd1 = enemies.first?.yFrac ?? rng.rnd1
        if (rng.rnd1 | rng.rnd2) == 0 { rng.rnd1 = 1 }

        scannerFailureDuration = 0
        commandFinished = true
        pendingDebrief = AwardsEvaluator.buildDebrief(
            commandNumber: commandNumber,
            starshipType: starshipType,
            escapeCapsuleLaunched: escapeCapsuleLaunched,
            escapeCapsuleDestroyed: escapeCapsuleDestroyed,
            totalScore: totalScore,
            previousTotalScore: previousTotalScore,
            bonusByte: rng.rnd2
        )
    }
}
