// Exact 6502 math, trigonometric lookup tables, square-table multipliers, 32-sector atan2,
// 16-bit xorshift RNG, and BCD arithmetic from Starship Command 2022 (starcommand_acme.asm).

import Foundation

public struct Rng6502 {
    public var rnd1: UInt8 = 0xCA
    public var rnd2: UInt8 = 0x00

    public init(rnd1: UInt8 = 0xCA, rnd2: UInt8 = 0x00) {
        self.rnd1 = rnd1
        self.rnd2 = rnd2
    }

    /// Exact port of `random_number_generator` (lines 4569–4582). Returns `rnd2` in A.
    @discardableResult
    public mutating func next() -> UInt8 {
        let c1 = rnd2 & 1
        var a = (rnd1 >> 1) | (c1 << 7)
        let c2 = rnd1 & 1
        a ^= rnd2
        rnd2 = a
        let c3 = a & 1
        a = (a >> 1) | (c2 << 7)
        _ = c3
        a ^= rnd1
        rnd1 = a
        a ^= rnd2
        rnd2 = a
        return rnd2
    }
}

public enum Math6502 {
    // MARK: - Trig & Correction Tables (lines 880–892, 9552–9572)

    public static let starshipRotationCosineTable: [UInt8] = [0, 0xFE, 0xF8, 0xEE, 0xE0, 0xCE]
    public static let starshipRotationSineTable: [UInt8] = [0, 2, 4, 6, 8, 10]

    // 32-entry signed 8-bit sine and cosine tables (amplitude 6; cosine overlaps sine at offset +24 mod 32)
    public static let sineTable: [UInt8] = [
        0, 1, 2, 3, 4, 5, 5, 6,
        6, 6, 5, 5, 4, 3, 2, 1,
        0, 0xFF, 0xFE, 0xFD, 0xFC, 0xFB, 0xFB, 0xFA,
        0xFA, 0xFA, 0xFB, 0xFB, 0xFC, 0xFD, 0xFE, 0xFF
    ]

    public static func cosine(_ angleIndex32: Int) -> UInt8 {
        sineTable[(angleIndex32 + 8) & 31]
    }

    public static func sine(_ angleIndex32: Int) -> UInt8 {
        sineTable[angleIndex32 & 31]
    }

    // Center-rotation correction tables for 16-bit objects (lines 9552–9561).
    // Note `rotated_x_correction_screens` overlaps `rotated_y_correction_screens` by 1 byte.
    public static let rotatedXCorrectionLSB: [UInt8] = [0, 0xFF, 0xFC, 0xF7, 0xF0, 0xE7]
    public static let rotatedXCorrectionScreens: [UInt8] = [0, 0, 1, 2, 3, 4]
    public static let rotatedYCorrectionLSB: [UInt8] = [0, 1, 4, 9, 0x10, 0x19]
    public static let rotatedYCorrectionScreens: [UInt8] = [0, 1, 2, 3, 4, 5]

    // Center-rotation correction tables for 24-bit enemy positions (lines 9563–9571)
    public static let rotatedXCorrectionFraction: [UInt8] = [0, 0xFE, 0xFF, 0xFC, 0xFA, 0xF6]
    public static let rotatedXCorrectionPixels: [UInt8] = [0, 0xFE, 0xFB, 0xF6, 0xEF, 0xE6]
    public static let rotatedYCorrectionFraction: [UInt8] = [1, 0, 2, 0, 0xFF, 0xFE]
    public static let rotatedYCorrectionPixels: [UInt8] = [0, 1, 4, 9, 0x0F, 0x18]

    // Circle pixel-walk delta tables (lines 986–1052)
    public static let segmentAngleToXDeltas: [Int8] = [
         1,  1,  1,  1,  1,  0,  1,  0,
         0, -1,  0, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1,  0, -1,  0,
         0,  1,  0,  1,  1,  1,  1,  1
    ]

    public static let segmentAngleToYDeltas: [Int8] = [
         0,  1,  0,  1,  1,  1,  1,  1,
         1,  1,  1,  1,  1,  0,  1,  0,
         0, -1,  0, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1,  0, -1,  0
    ]

    // MARK: - 512-entry Square Tables (lines 9764–9804)

    private static let squares: (low1: [UInt8], high1: [UInt8], low2: [UInt8], high2: [UInt8]) = {
        var l1 = [UInt8](repeating: 0, count: 512)
        var h1 = [UInt8](repeating: 0, count: 512)
        for i in 0..<512 {
            let sq = (i * i) >> 2
            l1[i] = UInt8(sq & 0xFF)
            h1[i] = UInt8((sq >> 8) & 0xFF)
        }
        var l2 = [UInt8](repeating: 0, count: 512)
        var h2 = [UInt8](repeating: 0, count: 512)
        for x in 0..<256 {
            let y = 255 - x
            h2[0x100 + x] = h1[x + 1]
            h2[y] = h1[x]
            l2[0x100 + x] = l1[x + 1]
            l2[y] = l1[x]
        }
        return (l1, h1, l2, h2)
    }()

    /// Fast 8x8 unsigned multiply using the exact 6502 square tables: returns (high, low).
    @inline(__always)
    public static func mul8x8(_ a: UInt8, _ x: UInt8) -> (high: UInt8, low: UInt8) {
        let idx1 = Int(a) + Int(x)
        let idx2 = Int(a ^ 0xFF) + Int(x)
        let (lo, borrow) = squares.low1[idx1].subtractingReportingBorrow(squares.low2[idx2])
        let hi = squares.high1[idx1] &- squares.high2[idx2] &- (borrow ? 1 : 0)
        return (hi, lo)
    }

    // MARK: - 32-sector atan2 (lines 5132–5298)

    private static let angleResult8: [UInt8] = [0x00, 0x18, 0x00, 0x08, 0x10, 0x18, 0x10, 0x08]
    private static let angleResult9: [UInt8] = [0x1F, 0x19, 0x01, 0x07, 0x11, 0x17, 0x0F, 0x09]
    private static let angleResult10: [UInt8] = [0x1E, 0x1A, 0x02, 0x06, 0x12, 0x16, 0x0E, 0x0A]
    private static let angleResult11: [UInt8] = [0x1D, 0x1B, 0x03, 0x05, 0x13, 0x15, 0x0D, 0x0B]
    private static let angleResult12: [UInt8] = [0x1C, 0x1C, 0x04, 0x04, 0x14, 0x14, 0x0C, 0x0C]

    /// Exact port of `calculate_enemy_ship_angle_to_starship` (accurate_atan2 = 0).
    /// Returns angle index `0..31` from center `(0x7F, 0x7F)` toward `(x, y)`.
    public static func angleToCenter(x: UInt8, y: UInt8) -> UInt8 {
        var temp8: UInt8 = 0
        var carry = true // SEC

        // Y diff from 0x7F
        let (yd1, b1) = y.subtractingReportingBorrow(0x7F)
        carry = !b1
        var yPix = yd1
        if (yPix & 0x80) != 0 {
            yPix ^= 0xFF
        }
        temp8 = (temp8 << 1) | (carry ? 1 : 0)

        // X diff from 0x7E (using carry from Y subtraction, matching 6502 lines 5192–5198)
        let (xd1, b2a) = x.subtractingReportingBorrow(0x7E)
        let (xd2, b2b) = xd1.subtractingReportingBorrow(carry ? 0 : 1)
        carry = !(b2a || b2b)
        var xPix = xd2
        if (xPix & 0x80) != 0 {
            xPix ^= 0xFF
        }
        temp8 = (temp8 << 1) | (carry ? 1 : 0)

        // Ensure xPix >= yPix
        let swapCarry = xPix >= yPix
        if !swapCarry {
            let tmp = yPix
            yPix = xPix
            xPix = tmp
        }
        temp8 = (temp8 << 1) | (swapCarry ? 1 : 0)

        let yIdx = Int(xPix)
        let tblIdx = Int(temp8 & 7)

        func highSlope(_ k: Int) -> UInt8 {
            // lines 5234–5235: SBC squares2_high + 255 - k, y (with C=1 from bcc/bcs path? Wait: let's match exact C)
            // In 6502: `cmp y_pixels` before `angle_8_or_greater` branched with `bcc` (C=0), `angle_9` branched with `bcc` (C=0),
            // `angle_10` branched with `bcc` (C=0), `angle_11` branched with `bcc` (C=0). Note `squares1_high[k+y] - squares2_high[255-k+y] - 1`
            let h1 = squares.high1[k + yIdx]
            let h2 = squares.high2[255 - k + yIdx]
            return h1 &- h2 &- 1
        }

        let xHalf = xPix >> 1
        if xHalf < yPix {
            // angle_10_or_greater: (xHalf + xPix) ror (with C=0 from bcc)
            let sum = UInt16(xHalf) + UInt16(xPix)
            let cmp192 = UInt8((sum >> 1) & 0xFF)
            if cmp192 < yPix {
                // angle_11_or_greater
                let prod = highSlope(210)
                return prod >= yPix ? angleResult11[tblIdx] : angleResult12[tblIdx]
            } else {
                let prod = highSlope(137)
                return prod >= yPix ? angleResult10[tblIdx] : angleResult11[tblIdx]
            }
        } else {
            let xQuarter = xHalf >> 1
            if xQuarter < yPix {
                // angle_9_or_greater
                let prod = highSlope(78)
                return prod >= yPix ? angleResult9[tblIdx] : angleResult10[tblIdx]
            }
            let xEighth = xQuarter >> 1
            if xEighth < yPix {
                // angle_8_or_greater
                let prod = highSlope(25)
                return prod < yPix ? angleResult9[tblIdx] : angleResult8[tblIdx]
            }
            return angleResult8[tblIdx]
        }
    }

    // MARK: - 16-bit & 24-bit Rotation / Velocity Transforms

    public struct RotationParams {
        public var eorMask: UInt8 = 0
        public var cosine: UInt8 = 0
        public var sineMag: UInt8 = 0
        public var rotMag: Int = 0
        public var velHigh: UInt8 = 0
        public var velLow: UInt8 = 0

        public init() {}
    }

    /// Exact port of `multiply_object_position_by_starship_rotation_sine_magnitude` (lines 9359–9392).
    private static func mul16x8Sine(frac x: UInt8, pix y: UInt8, sineMag: UInt8) -> (frac: UInt8, pix: UInt8) {
        let t = mul8x8(sineMag, x).high
        let (hi, prodLow) = mul8x8(sineMag, y)
        let (outPix, c) = t.addingReportingCarry(prodLow)
        let outFrac = hi &+ (c ? 1 : 0)
        return (outFrac, outPix)
    }

    /// Exact port of `multiply_object_position_by_starship_rotation_cosine` (lines 9402–9436).
    private static func mul16x8Cosine(frac x: UInt8, pix y: UInt8, cosine: UInt8) -> (low: UInt8, high: UInt8) {
        if y == 0 {
            return (0, 0)
        }
        var temp8 = y
        let hi = mul8x8(cosine, y).high
        // lines 9421–9430: sbc temp8; adc temp_x; bcs +; dec temp8
        let (sub, b) = hi.subtractingReportingBorrow(temp8)
        _ = b
        let (sum, c) = sub.addingReportingCarry(x)
        if !c {
            temp8 &-= 1
        }
        return (sum, temp8)
    }

    /// Exact port of `update_object_position_for_starship_rotation_and_speed` (lines 9439–9549)
    /// for 16-bit objects (stars, starship torpedoes, enemy torpedoes, escape capsule).
    public static func updateObjectPosition16(
        xFrac: inout UInt8, xPix: inout UInt8,
        yFrac: inout UInt8, yPix: inout UInt8,
        params: RotationParams
    ) {
        var oxFrac = xFrac ^ params.eorMask
        var oxPix = xPix ^ params.eorMask
        var oyFrac = yFrac
        var oyPix = yPix

        if params.sineMag != 0 {
            // X' = Y*sine + X*cosine
            let (sineYFrac, sineYPix) = mul16x8Sine(frac: oyFrac, pix: oyPix, sineMag: params.sineMag)
            let (cosXFrac, cosXPix) = mul16x8Cosine(frac: oxFrac, pix: oxPix, cosine: params.cosine)
            let (t9, c1) = cosXFrac.addingReportingCarry(sineYPix)
            let t10 = cosXPix &+ sineYFrac &+ (c1 ? 1 : 0)

            // Y' = Y*cosine - X*sine
            let (sineXFrac, sineXPix) = mul16x8Sine(frac: oxFrac, pix: oxPix, sineMag: params.sineMag)
            let (cosYFrac, cosYPix) = mul16x8Cosine(frac: oyFrac, pix: oyPix, cosine: params.cosine)
            let (nyFrac, b1) = cosYFrac.subtractingReportingBorrow(sineXPix)
            let nyPix = cosYPix &- sineXFrac &- (b1 ? 1 : 0)

            let mag = params.rotMag
            let (cxFrac, b2) = t9.subtractingReportingBorrow(rotatedXCorrectionLSB[mag])
            let cxPix = t10 &- rotatedXCorrectionScreens[mag] &- (b2 ? 1 : 0)
            oxFrac = cxFrac ^ params.eorMask
            oxPix = cxPix ^ params.eorMask

            let (cyFrac, c2) = nyFrac.addingReportingCarry(rotatedYCorrectionLSB[mag])
            let cyPix = nyPix &+ rotatedYCorrectionScreens[mag] &+ (c2 ? 1 : 0)
            oyFrac = cyFrac
            oyPix = cyPix
        }

        let (vyFrac, c3) = oyFrac.addingReportingCarry(params.velLow)
        let vyPix = oyPix &+ params.velHigh &+ (c3 ? 1 : 0)

        xFrac = oxFrac
        xPix = oxPix
        yFrac = vyFrac
        yPix = vyPix
    }

    /// Exact port of `mul24x8` (lines 1287–1315): `(frac, pix, scr) * t` -> `(mult, outFrac, outPix)`.
    private static func mul24x8(frac: UInt8, pix: UInt8, scr: UInt8, t tIn: UInt8) -> (mult: UInt8, outFrac: UInt8, outPix: UInt8) {
        var mult: UInt8 = 0
        var outFrac: UInt8 = 0
        var outPix: UInt8 = 0
        var t = tIn
        for _ in 0..<8 {
            let bit = (t & 1) != 0
            t >>= 1
            var carry = false
            if bit {
                let (p, c1) = outPix.addingReportingCarry(frac)
                outPix = p
                let (f, c2) = addWithCarry(outFrac, pix, c1)
                outFrac = f
                let (m, c3) = addWithCarry(mult, scr, c2)
                mult = m
                carry = c3
            }
            let nextC1 = (mult & 1) != 0
            mult = (mult >> 1) | (carry ? 0x80 : 0)
            let nextC2 = (outFrac & 1) != 0
            outFrac = (outFrac >> 1) | (nextC1 ? 0x80 : 0)
            outPix = (outPix >> 1) | (nextC2 ? 0x80 : 0)
        }
        return (mult, outFrac, outPix)
    }

    private static func mulEnemyCosine(frac: UInt8, pix: UInt8, scr: UInt8, cosine: UInt8) -> (t9: UInt8, t10: UInt8, seg: UInt8) {
        let (t, _) = mul8x8(cosine, pix)
        let (hiC, prodLow) = mul8x8(cosine, scr)
        let (sumLow, c1) = t.addingReportingCarry(prodLow)
        let t8 = hiC &+ (c1 ? 1 : 0)

        let (s0, c2) = sumLow.addingReportingCarry(frac)
        let (y, c3) = addWithCarry(t8, pix, c2)
        let seg0 = scr &+ (c3 ? 1 : 0)

        let (t9, b1) = s0.subtractingReportingBorrow(pix)
        let (t10, b2) = subWithBorrow(y, scr, b1)
        let seg = seg0 &- (b2 ? 1 : 0)
        return (t9, t10, seg)
    }

    /// Exact port of `apply_starship_rotation_and_velocity_to_enemy_ships` (lines 1385–1508).
    public static func updateEnemyPosition24(
        prevXFrac: UInt8, prevXPix: UInt8, prevXScr: UInt8,
        prevYFrac: UInt8, prevYPix: UInt8, prevYScr: UInt8,
        xFrac: inout UInt8, xPix: inout UInt8, xScr: inout UInt8,
        yFrac: inout UInt8, yPix: inout UInt8, yScr: inout UInt8,
        starshipRotation: UInt8,
        params: RotationParams
    ) {
        if params.sineMag != 0 {
            var exFrac = prevXFrac
            let (epx, cx) = prevXPix.addingReportingCarry(0x80)
            var exPix = epx
            var exScr = prevXScr &+ (cx ? 1 : 0)

            let eyFrac = prevYFrac
            let (epy, cy) = prevYPix.addingReportingCarry(0x80)
            let eyPix = epy
            let eyScr = prevYScr &+ (cy ? 1 : 0)

            // If starshipRotation is positive (< $80, rotating clockwise), invert X
            if (starshipRotation & 0x80) == 0 {
                exFrac ^= 0xFF
                exPix ^= 0xFF
                exScr ^= 0xFF
            }

            // X' = Y*sine + X*cosine
            let sY = mul24x8(frac: eyFrac, pix: eyPix, scr: eyScr, t: params.sineMag)
            let cX = mulEnemyCosine(frac: exFrac, pix: exPix, scr: exScr, cosine: params.cosine)
            let (xp, c1) = cX.t9.addingReportingCarry(sY.outPix)
            let (yp, c2) = addWithCarry(cX.t10, sY.outFrac, c1)
            let t11 = cX.seg &+ sY.mult &+ (c2 ? 1 : 0)

            // Y' = Y*cosine - X*sine
            let sX = mul24x8(frac: exFrac, pix: exPix, scr: exScr, t: params.sineMag)
            let cY = mulEnemyCosine(frac: eyFrac, pix: eyPix, scr: eyScr, cosine: params.cosine)
            let (nyFrac, b1) = cY.t9.subtractingReportingBorrow(sX.outPix)
            let (nyPix, b2) = subWithBorrow(cY.t10, sX.outFrac, b1)
            let nyScr = cY.seg &- sX.mult &- (b2 ? 1 : 0)

            let mag = params.rotMag
            let (cxFrac, bx1) = xp.subtractingReportingBorrow(rotatedXCorrectionFraction[mag])
            let (cxPix, bx2) = subWithBorrow(yp, rotatedXCorrectionPixels[mag], bx1)
            let cxScr = t11 &- rotatedXCorrectionScreens[mag] &- (bx2 ? 1 : 0)

            xFrac = cxFrac ^ params.eorMask
            xPix = cxPix ^ params.eorMask
            xScr = cxScr ^ params.eorMask

            let (fyFrac, by1) = nyFrac.addingReportingCarry(rotatedYCorrectionFraction[mag])
            let (fyPix, by2) = addWithCarry(nyPix, rotatedYCorrectionPixels[mag], by1)
            let fyScr = nyScr &+ rotatedYCorrectionScreens[mag] &+ (by2 ? 1 : 0)

            let (syPix, bs1) = fyPix.subtractingReportingBorrow(0x80)
            yFrac = fyFrac
            yPix = syPix
            yScr = fyScr &- (bs1 ? 1 : 0)

            let (sxPix, bs2) = xPix.subtractingReportingBorrow(0x80)
            xPix = sxPix
            xScr = xScr &- (bs2 ? 1 : 0)
        } else {
            xFrac = prevXFrac
            xPix = prevXPix
            xScr = prevXScr
            yFrac = prevYFrac
            yPix = prevYPix
            yScr = prevYScr
        }

        // apply_starship_velocity_to_enemy_ship
        let (vyFrac, cv1) = yFrac.addingReportingCarry(params.velLow)
        let (vyPix, cv2) = addWithCarry(yPix, params.velHigh, cv1)
        yFrac = vyFrac
        yPix = vyPix
        yScr = yScr &+ (cv2 ? 1 : 0)
    }

    @inline(__always)
    private static func addWithCarry(_ a: UInt8, _ b: UInt8, _ carryIn: Bool) -> (UInt8, Bool) {
        let sum = UInt16(a) + UInt16(b) + (carryIn ? 1 : 0)
        return (UInt8(sum & 0xFF), sum > 0xFF)
    }

    @inline(__always)
    private static func subWithBorrow(_ a: UInt8, _ b: UInt8, _ borrowIn: Bool) -> (UInt8, Bool) {
        let diff = Int(a) - Int(b) - (borrowIn ? 1 : 0)
        return (UInt8(bitPattern: Int8(truncatingIfNeeded: diff)), diff < 0)
    }

    // MARK: - BCD Arithmetic

    /// Converts an integer `0...999999` to 3-byte BCD `(low, mid, high)` (little-endian bytes, matching `score_as_bcd`).
    public static func toBCD(_ value: Int) -> (low: UInt8, mid: UInt8, high: UInt8) {
        let v = max(0, min(value, 999_999))
        let d0 = v % 10
        let d1 = (v / 10) % 10
        let d2 = (v / 100) % 10
        let d3 = (v / 1000) % 10
        let d4 = (v / 10000) % 10
        let d5 = (v / 100000) % 10
        return (UInt8((d1 << 4) | d0), UInt8((d3 << 4) | d2), UInt8((d5 << 4) | d4))
    }

    public static func fromBCD(_ bcd: (low: UInt8, mid: UInt8, high: UInt8)) -> Int {
        func byteVal(_ b: UInt8) -> Int { Int(b >> 4) * 10 + Int(b & 0x0F) }
        return byteVal(bcd.high) * 10000 + byteVal(bcd.mid) * 100 + byteVal(bcd.low)
    }
}

private extension UInt8 {
    func addingReportingCarry(_ other: UInt8) -> (UInt8, Bool) {
        let (res, overflow) = self.addingReportingOverflow(other)
        return (res, overflow)
    }

    func subtractingReportingBorrow(_ other: UInt8) -> (UInt8, Bool) {
        let (res, overflow) = self.subtractingReportingOverflow(other)
        return (res, overflow)
    }
}
