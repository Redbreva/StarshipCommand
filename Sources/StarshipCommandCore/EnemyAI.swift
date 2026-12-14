// Enemy ship state, 8 AI behaviour routines (mapped over 4-bit type 0..15),
// defensive damage/angle retreats, cloaking, Command 1..13+ difficulty progression,
// and the 2022 Edition gentle speed ramp on Commands 1 and 2.

import Foundation

public struct EnemyShip: Sendable {
    public var xFrac: UInt8 = 0
    public var xPix: UInt8 = 0
    public var xScr: UInt8 = 0x7F
    public var yFrac: UInt8 = 0
    public var yPix: UInt8 = 0
    public var yScr: UInt8 = 0x7F

    public var prevOnScreen: Bool = false
    public var prevXPix: UInt8 = 0
    public var prevYPix: UInt8 = 0
    public var prevAngle: UInt8 = 0

    /// 0 = off main screen, true when (xScr, yScr) == ($7F, $7F)
    public var onScreen: Bool = false
    public var velocity: UInt8 = 0xFF
    /// 0..255 angle (top 5 bits = 0..31 index)
    public var angle: UInt8 = 0
    public var energy: UInt8 = 0xFF

    /// Bits 0..3: behaviour (0..15); bit 4 ($10): cluster; bit 5 ($20): defensiveAngle; bit 6 ($40): defensiveDamage;
    /// OR when energy == 0: explosion timer (counting down from 37 to 0).
    public var flagsOrExplosionTimer: UInt8 = 0

    /// Bits 0..3: hit count; bit 4 ($10): beh0_above / kamikaze1; bit 5 ($20): kamikaze2;
    /// bit 6 ($40): retreatingAngle; bit 7 ($80): retreating.
    public var tempFlags: UInt8 = 0

    /// 0 = class 0, 1 = class 1 (cloakable), 4+ = cloaked (bit 2 set).
    public var type: UInt8 = 0
    public var isCloaked: Bool { type >= 4 }
    public var baseClass: Int { Int(type & 1) }

    /// Upper 4 bits = max cooldown, lower 4 bits = current cooldown.
    public var firingCooldown: UInt8 = 0
    public var explosionSlot: Int = 0 // 1..8 when exploding, 0 otherwise

    public var isExploding: Bool { energy == 0 }
}

public struct CommandDifficulty: Sendable {
    public var probDefensiveDamage: UInt8 = 0xC0
    public var probDefensiveAngle: UInt8 = 0x82
    public var probClusterTorpedoes: UInt8 = 0x04
    public var probSecondType: UInt8 = 0x02
    public var maxCooldownIndex: Int = 0
    public var maxStars: Int = 17
    public var desiredIntactVelocity: UInt8 = 12

    public static let maxCooldownPerCommand: [UInt8] = [15, 13, 11, 9, 7, 5, 3, 2]
    public static let initialEnemySpeedPerCommand: [UInt8] = [12, 18, 24]

    public mutating func advance(toCommand commandNumber: Int) {
        if commandNumber == 1 {
            probDefensiveDamage = 0xC0
            probDefensiveAngle = 0x82
            probClusterTorpedoes = 0x04
            probSecondType = 0x02
            maxCooldownIndex = 0
            maxStars = 17
            desiredIntactVelocity = Self.initialEnemySpeedPerCommand[0]
            return
        }
        maxCooldownIndex += 1
        if probDefensiveDamage != 0x20 { probDefensiveDamage &-= 20 }
        if probDefensiveAngle != 0x04 { probDefensiveAngle &-= 14 }
        if probClusterTorpedoes != 0xB8 { probClusterTorpedoes &+= 15 }
        if probSecondType != 0xFF { probSecondType &+= 23 }
        if maxStars > 1 { maxStars -= 2 }
        if commandNumber >= 3 {
            desiredIntactVelocity = 24
        } else {
            desiredIntactVelocity = Self.initialEnemySpeedPerCommand[commandNumber - 1]
        }
    }
}

public enum EnemyAI {
    // `enemy_ship_behaviour_routine_low_table` (lines 5643–5659)
    private static let behaviourMap: [Int] = [
        0, 1, 2, 3, 4, 5, 6, 7,
        4, 0, 7, 5, 6, 2, 3, 1
    ]
    // `angle_to_action_table` (line 5641)
    private static let angleToActionTable: [UInt8] = [0, 0, 1, 3, 7, 5, 2, 2]

    public static func spawn(difficulty: CommandDifficulty, rng: inout Rng6502) -> EnemyShip {
        var e = EnemyShip()
        e.energy = 0xFF
        e.explosionSlot = 0
        e.tempFlags = 0

        let b = rng.next() & 0x0F
        var flags = b

        // Spawn coordinates: one screen coordinate in {$5F, $9F}, the other in $70..$8F
        var yScr: UInt8 = (rng.rnd2 & 0x80) != 0 ? 0x9F : 0x5F
        var xScr: UInt8 = (rng.rnd1 & 0x1F) &+ 0x70
        if (rng.rnd2 & 0x40) != 0 {
            swap(&xScr, &yScr)
        }
        e.xScr = xScr
        e.yScr = yScr
        e.xPix = 0
        e.xFrac = 0
        e.yPix = 0
        e.yFrac = 0

        let angToStarship = Math6502.angleToCenter(x: xScr, y: yScr)
        e.angle = (angToStarship ^ 0x10) << 3

        rng.next()
        if difficulty.probDefensiveDamage >= rng.rnd2 { flags |= 0x40 }
        if difficulty.probDefensiveAngle >= rng.rnd1 { flags |= 0x20 }
        rng.next()
        if difficulty.probClusterTorpedoes >= rng.rnd1 { flags |= 0x10 }
        e.flagsOrExplosionTimer = flags

        e.type = difficulty.probSecondType >= rng.rnd2 ? 1 : 0

        rng.next()
        let cdIdx = min(difficulty.maxCooldownIndex, 7)
        var mask = CommandDifficulty.maxCooldownPerCommand[cdIdx]
        var cdAccum: UInt8 = 0
        for _ in 0..<4 {
            let lsb = (mask & 1) != 0
            mask >>= 1
            var sum = UInt16(cdAccum)
            if lsb { sum += UInt16(rng.rnd2) }
            cdAccum = UInt8(sum >> 1)
        }
        e.firingCooldown = (cdAccum &+ 0x10) & 0xF0
        e.onScreen = false
        e.prevOnScreen = false
        e.velocity = 0xFF
        return e
    }

    public static func update(
        index: Int,
        enemies: inout [EnemyShip],
        starshipHasExploded: Bool,
        starshipVelHigh: UInt8,
        starshipVelLow: UInt8,
        difficulty: CommandDifficulty,
        regenTickZero: Bool,
        rng: inout Rng6502,
        canFireTorpedo: (_ enemy: inout EnemyShip, _ desiredAngle5: UInt8) -> Void
    ) {
        var e = enemies[index]
        if e.energy == 0 {
            enemies[index].tempFlags &= 0xF0
            return
        }
        if starshipHasExploded {
            e.velocity = e.velocity > 0 ? e.velocity - 1 : 0
            e.tempFlags &= 0xF0
            enemies[index] = e
            return
        }

        var desiredVel: UInt8 = e.energy == 0xFF
            ? difficulty.desiredIntactVelocity
            : ((e.energy >> 4) &+ 6)

        if (e.firingCooldown & 0x0F) != 0 {
            e.firingCooldown &-= 1
        }
        if regenTickZero && !e.isCloaked {
            e.energy = e.energy == 0xFF ? 0xFF : e.energy &+ 1
        }

        var desiredAngle5: UInt8 = 0
        let skipBehaviour = handleDefensiveBehaviour(
            enemy: &e,
            desiredVel: desiredVel,
            desiredAngle5: &desiredAngle5
        )

        if !skipBehaviour {
            let rawType = Int(e.flagsOrExplosionTimer & 0x0F)
            let routine = behaviourMap[rawType]
            runBehaviourRoutine(
                routine,
                enemy: &e,
                enemyRemainingCount: UInt8(8 - index),
                desiredVel: &desiredVel,
                desiredAngle5: &desiredAngle5,
                starshipVelHigh: starshipVelHigh,
                starshipVelLow: starshipVelLow,
                canFireTorpedo: canFireTorpedo
            )

            // Distance velocity boost if very far away (lines 7400–7421)
            let dx = (e.xScr & 0x80) != 0 ? e.xScr : (e.xScr ^ 0xFF)
            let dy = (e.yScr & 0x80) != 0 ? e.yScr : (e.yScr ^ 0xFF)
            let sumDist = dx &+ dy
            if sumDist >= 6 && e.velocity < 0x22 {
                let boosted = UInt16(sumDist) + 0x50
                e.velocity = boosted > 0xFF ? 0xFF : UInt8(boosted)
            }
        }

        rng.next()
        if rng.rnd1 < 6 {
            let nb = rng.rnd2 & 0x0F
            e.flagsOrExplosionTimer = (e.flagsOrExplosionTimer & 0xF0) | nb
            e.tempFlags = 0
        } else {
            e.tempFlags &= 0xF0
        }

        enemies[index] = e
    }

    private static func handleDefensiveBehaviour(
        enemy e: inout EnemyShip,
        desiredVel: UInt8,
        desiredAngle5: inout UInt8
    ) -> Bool {
        if !e.onScreen {
            e.tempFlags &= 0x3F
            return false
        }
        desiredAngle5 = Math6502.angleToCenter(x: e.xPix, y: e.yPix)
        var tFlags = e.tempFlags
        if (tFlags & 0x80) == 0 && (e.flagsOrExplosionTimer & 0x40) != 0 && (tFlags & 0x0F) != 0 {
            tFlags |= 0x80
        }
        if (e.flagsOrExplosionTimer & 0x20) != 0 {
            if (tFlags & 0x40) == 0 {
                if ((desiredAngle5 &+ 3) & 0x1F) < 7 {
                    tFlags |= 0x40
                }
            } else {
                if ((desiredAngle5 &+ 5) & 0x1F) >= 11 {
                    tFlags &= 0xBF
                }
            }
        }
        e.tempFlags = tFlags
        if (tFlags & 0xC0) != 0 {
            _ = turnTowardDesiredAngle(&e, desiredAngle5: desiredAngle5)
            adjustVelocity(&e, desired: desiredVel)
            return true
        }
        return false
    }

    private static func runBehaviourRoutine(
        _ routine: Int,
        enemy e: inout EnemyShip,
        enemyRemainingCount: UInt8,
        desiredVel: inout UInt8,
        desiredAngle5: inout UInt8,
        starshipVelHigh: UInt8,
        starshipVelLow: UInt8,
        canFireTorpedo: (_ enemy: inout EnemyShip, _ desiredAngle5: UInt8) -> Void
    ) {
        switch routine {
        case 0:
            // Timid ship, retreats upwards as soon as on screen
            if (e.tempFlags & 0x10) == 0 {
                if e.xScr != 0x7F || e.yScr != 0x7E {
                    let base = Math6502.angleToCenter(x: e.xScr, y: e.yScr &+ 1)
                    _ = turnTowardAngleAccountingForVel(&e, baseAngle5: base, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                    desiredVel = desiredVel &+ 0x0A
                    adjustVelocity(&e, desired: desiredVel)
                    return
                }
                e.tempFlags |= 0x10
            }
            desiredVel = 4
            adjustVelocity(&e, desired: desiredVel)
            if e.onScreen {
                let diff = turnTowardAngleAccountingForVel(&e, baseAngle5: desiredAngle5, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                if diff == 0 {
                    canFireTorpedo(&e, desiredAngle5)
                }
            } else {
                turnTowardStarshipUsingScreens(&e, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                if e.yScr >= 0x80 {
                    e.tempFlags &= 0xEF
                }
            }

        case 1:
            if e.onScreen {
                let d = rectDistAccountingForVel(e, velHigh: starshipVelHigh, velLow: starshipVelLow)
                if d < 0x40 {
                    retreat(&e, desiredVel: desiredVel, desiredAngle5: desiredAngle5)
                    return
                }
                let limit = starshipVelHigh &* 6
                if limit < desiredVel { desiredVel = limit }
                let diff = turnTowardAngleAccountingForVel(&e, baseAngle5: desiredAngle5, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                if diff == 0 { canFireTorpedo(&e, desiredAngle5) }
            } else {
                turnTowardStarshipUsingScreens(&e, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
            }
            adjustVelocity(&e, desired: desiredVel)

        case 2:
            if e.onScreen {
                let d = rectDist(e)
                if d < 0x46 {
                    retreat(&e, desiredVel: desiredVel, desiredAngle5: desiredAngle5)
                    return
                }
                if d < 0x6E {
                    if e.velocity > 0 { e.velocity &-= 1 }
                    let diff = turnTowardAngleAccountingForVel(&e, baseAngle5: desiredAngle5, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                    if diff == 0 { canFireTorpedo(&e, desiredAngle5) }
                    return
                }
                _ = turnTowardAngleAccountingForVel(&e, baseAngle5: desiredAngle5, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
            } else {
                turnTowardStarshipUsingScreens(&e, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
            }
            adjustVelocity(&e, desired: desiredVel)

        case 3:
            if e.onScreen {
                let diff = turnTowardAngleAccountingForVel(&e, baseAngle5: desiredAngle5, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                if diff == 0 { canFireTorpedo(&e, desiredAngle5) }
                if rectDist(e) < 0x78 {
                    if e.velocity > 0 { e.velocity &-= 1 }
                }
            } else {
                turnTowardStarshipUsingScreens(&e, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                adjustVelocity(&e, desired: desiredVel)
            }

        case 4:
            if e.onScreen {
                if rectDist(e) < 0x64 {
                    if e.velocity > 0 { e.velocity &-= 1 }
                } else {
                    adjustVelocity(&e, desired: desiredVel)
                }
                let diff = turnTowardAngleAccountingForVel(&e, baseAngle5: desiredAngle5, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                if diff == 0 { canFireTorpedo(&e, desiredAngle5) }
            } else {
                turnTowardStarshipUsingScreens(&e, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                adjustVelocity(&e, desired: desiredVel)
            }

        case 5:
            if e.onScreen {
                if rectDist(e) < 0x50 {
                    retreat(&e, desiredVel: desiredVel, desiredAngle5: desiredAngle5)
                    return
                }
                let diff = turnTowardAngleAccountingForVel(&e, baseAngle5: desiredAngle5, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                if diff == 0 { canFireTorpedo(&e, desiredAngle5) }
            } else {
                turnTowardStarshipUsingScreens(&e, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
            }
            adjustVelocity(&e, desired: desiredVel)

        case 6:
            if e.onScreen {
                let diff = turnTowardAngleAccountingForVel(&e, baseAngle5: desiredAngle5, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                if diff == 0 { canFireTorpedo(&e, desiredAngle5) }
                let speedCap: UInt8
                if (e.yPix & 0x80) == 0 {
                    speedCap = 1
                } else {
                    let s = Int(e.yPix & 0x7F) / 2 + Int(enemyRemainingCount) - 6
                    speedCap = s >= 1 ? UInt8(s) : 1
                }
                if speedCap < desiredVel { desiredVel = speedCap }
            } else {
                turnTowardStarshipUsingScreens(&e, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
            }
            adjustVelocity(&e, desired: desiredVel)

        default: // 7: kamikaze rammer when starship speed >= 2
            desiredVel = desiredVel &+ 8
            if e.onScreen {
                var tFlags = e.tempFlags
                if (tFlags & 0x10) == 0 && (tFlags & 0x20) == 0 && starshipVelHigh >= 2 {
                    tFlags |= 0x10
                    e.tempFlags = tFlags
                }
                if (tFlags & 0x10) != 0 {
                    let rotAngle = ((desiredAngle5 >> 1) &+ 8) & 0x1F
                    _ = turnTowardAngleAccountingForVel(&e, baseAngle5: rotAngle, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                    if (e.yPix & 0x80) == 0 && (e.xPix &- 0x60) < 0x40 {
                        e.tempFlags ^= 0x30
                    }
                    adjustVelocity(&e, desired: desiredVel)
                    return
                }
                if rectDist(e) < 0x69 {
                    if e.velocity > 0 { e.velocity &-= 1 }
                    if e.velocity > 0 { e.velocity &-= 1 }
                } else {
                    e.tempFlags &= 0xCF
                    adjustVelocity(&e, desired: desiredVel)
                }
                let diff = turnTowardAngleAccountingForVel(&e, baseAngle5: desiredAngle5, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                if diff == 0 { canFireTorpedo(&e, desiredAngle5) }
            } else {
                turnTowardStarshipUsingScreens(&e, desiredAngle5: &desiredAngle5, velHigh: starshipVelHigh, velLow: starshipVelLow)
                adjustVelocity(&e, desired: desiredVel)
            }
        }
    }

    private static func retreat(_ e: inout EnemyShip, desiredVel: UInt8, desiredAngle5: UInt8) {
        e.tempFlags |= 0x80
        _ = turnTowardDesiredAngle(&e, desiredAngle5: desiredAngle5)
        adjustVelocity(&e, desired: desiredVel)
    }

    private static func adjustVelocity(_ e: inout EnemyShip, desired: UInt8) {
        if desired == e.velocity { return }
        if desired > e.velocity {
            e.velocity &+= 1
        } else {
            e.velocity &-= 1
        }
    }

    private static func rectDist(_ e: EnemyShip) -> UInt8 {
        let dx = (e.xPix & 0x80) != 0 ? e.xPix : (e.xPix ^ 0xFF)
        let dy = (e.yPix & 0x80) != 0 ? e.yPix : (e.yPix ^ 0xFF)
        return dx &+ dy
    }

    private static func rectDistAccountingForVel(_ e: EnemyShip, velHigh: UInt8, velLow: UInt8) -> UInt8 {
        let dx = (e.xPix & 0x80) != 0 ? e.xPix : (e.xPix ^ 0xFF)
        let vScaled = UInt8(((UInt16(velHigh) << 8 | UInt16(velLow)) >> 5) & 0xFF)
        let yAdj = vScaled &+ e.yPix
        let dy = (yAdj & 0x80) != 0 ? yAdj : (yAdj ^ 0xFF)
        return dx &+ dy
    }

    private static func turnTowardStarshipUsingScreens(
        _ e: inout EnemyShip,
        desiredAngle5: inout UInt8,
        velHigh: UInt8,
        velLow: UInt8
    ) {
        let base = Math6502.angleToCenter(x: e.xScr, y: e.yScr)
        _ = turnTowardAngleAccountingForVel(&e, baseAngle5: base, desiredAngle5: &desiredAngle5, velHigh: velHigh, velLow: velLow)
    }

    private static func turnTowardAngleAccountingForVel(
        _ e: inout EnemyShip,
        baseAngle5: UInt8,
        desiredAngle5: inout UInt8,
        velHigh: UInt8,
        velLow: UInt8
    ) -> UInt8 {
        var ang = baseAngle5 ^ 0x10
        var mag = ang
        var inv = false
        if mag >= 0x11 {
            mag = (mag ^ 0x1F) &+ 1
            inv = true
        }
        var sinVal = Math6502.sineTable[Int(mag & 31)]
        let vel8 = UInt8(((UInt16(velHigh) << 8 | UInt16(velLow)) >> 5) & 0xFF)
        var prod: UInt8 = 0
        for _ in 0..<3 {
            let bit = (sinVal & 1) != 0
            sinVal >>= 1
            var sum = UInt16(prod)
            if bit { sum += UInt16(vel8) }
            prod = UInt8(sum >> 1)
        }
        let shifted = prod >> 1
        var delta: UInt8 = 0
        if shifted >= 2 { delta += 1 }
        if shifted >= 5 { delta += 1 }
        if shifted >= 8 { delta += 1 }
        if shifted >= 11 { delta += 1 }
        if shifted >= 14 { delta += 1 }
        if inv {
            delta = (delta ^ 0x1F) &+ 1
        }
        ang = (ang &- delta) & 0x1F
        desiredAngle5 = ang
        return turnTowardDesiredAngle(&e, desiredAngle5: ang)
    }

    private static func turnTowardDesiredAngle(_ e: inout EnemyShip, desiredAngle5: UInt8) -> UInt8 {
        let cur = e.angle >> 3
        let diff = cur &- desiredAngle5
        if diff == 0 { return 0 }
        var action = angleToActionTable[Int((diff >> 2) & 7)]
        let bit0 = (action & 1) != 0
        action >>= 1
        if bit0 {
            if e.velocity > 0 { e.velocity &-= 1 }
            let bit1 = (action & 1) != 0
            action >>= 1
            if bit1 && e.velocity > 0 { e.velocity &-= 1 }
        }
        if (action & 1) != 0 {
            e.angle &+= 2
        } else {
            e.angle &-= 2
        }
        return (e.angle >> 3) &- desiredAngle5
    }
}
