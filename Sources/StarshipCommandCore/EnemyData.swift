// All 6 alien enemy designs (5-angle definitions expanded to 32 orientations via
// reflection/rotation, exact port of `fill_one_enemy_cache`, `convert_enemy_5to7`,
// `convert_enemy_8to31`, plus the 128-star Frontiers spinning globe tables).

import Foundation

public struct EnemyArc: Sendable, Equatable {
    public var dx: Int8
    public var dy: Int8
    public var startAngle: UInt8
    public var length: UInt8

    public init(_ dx: Int8, _ dy: Int8, _ startAngle: UInt8, _ length: UInt8) {
        self.dx = dx
        self.dy = dy
        self.startAngle = startAngle
        self.length = length
    }
}

public struct EnemyDefinition: Sendable {
    public let index: Int
    public let name: String
    public let arcCount: Int
    /// First 5 angles (0..4, covering 0..45 degrees).
    public let baseAngles: [[EnemyArc]]

    /// Expands angles 0..4 into all 32 orientations (0..31), exact port of `fill_one_enemy_cache`.
    public func expandAll32Angles() -> [[EnemyArc]] {
        var cache: [[EnemyArc]] = Array(repeating: [], count: 32)
        for a in 0..<5 {
            cache[a] = baseAngles[a]
        }
        // Angles 5, 6, 7 reflect angles 3, 2, 1 (`convert_enemy_5to7`, lines 3740–3790)
        for idx in 0..<3 {
            let srcAngle = 3 - idx
            let dstAngle = 5 + idx
            cache[dstAngle] = cache[srcAngle].map { arc in
                let endAngle = Int((arc.startAngle &+ arc.length &- 1) & 31)
                let s = Int(arc.startAngle & 31)
                let nx = Int8(truncatingIfNeeded: Int(EnemyData.centreArrayDY[s]) - Int(EnemyData.centreArrayDY[endAngle]) - Int(arc.dy))
                let ny = Int8(truncatingIfNeeded: Int(EnemyData.centreArrayDX[s]) - Int(EnemyData.centreArrayDX[endAngle]) - Int(arc.dx))
                let nStart = UInt8((40 - endAngle) & 31)
                return EnemyArc(nx, ny, nStart, arc.length)
            }
        }
        // Angles 8..31 rotate angles 0..23 by +90 degrees (`convert_enemy_8to31`, lines 3795–3824)
        for dst in 8..<32 {
            let src = dst - 8
            cache[dst] = cache[src].map { arc in
                let nx = Int8(truncatingIfNeeded: -Int(arc.dy))
                let ny = arc.dx
                let nStart = (arc.startAngle &+ 8) & 31
                return EnemyArc(nx, ny, nStart, arc.length)
            }
        }
        return cache
    }
}

public enum EnemyData {
    // Circle perimeter offsets from centre (lines 3574–3579).
    // Note centre_array_dy overlaps the first 24 entries of centre_array_dx in 6502;
    // specifically dy[i] = dx[(i + 24) & 31] (negative cosine).
    public static let centreArrayDX: [Int8] = [
         0,  1,  2,  3,  4,  5,  5,  6,  6,  6,  5,  5,  4,  3,  2,  1,
         0, -1, -2, -3, -4, -5, -5, -6, -6, -6, -5, -5, -4, -3, -2, -1
    ]
    public static let centreArrayDY: [Int8] = [
        -6, -6, -5, -5, -4, -3, -2, -1,  0,  1,  2,  3,  4,  5,  5,  6,
         6,  6,  5,  5,  4,  3,  2,  1,  0, -1, -2, -3, -4, -5, -5, -6
    ]

    public static let enemies: [EnemyDefinition] = [
        // Enemy 0 (Original saucer/delta)
        EnemyDefinition(index: 0, name: "KLINGON RAIDER", arcCount: 5, baseAngles: [
            [EnemyArc( 3,-1, 3, 9), EnemyArc(-5, 7,21, 9), EnemyArc(-4, 6,28, 9), EnemyArc(-1, 3,21, 7), EnemyArc( 0,-4, 4, 8)],
            [EnemyArc( 3, 0, 4, 9), EnemyArc(-6, 6,22, 9), EnemyArc(-5, 5,29, 9), EnemyArc(-1, 3,22, 7), EnemyArc( 1,-4, 5, 8)],
            [EnemyArc( 4, 0, 5, 9), EnemyArc(-7, 4,23, 9), EnemyArc(-6, 4,30, 9), EnemyArc(-2, 2,23, 7), EnemyArc( 2,-4, 6, 8)],
            [EnemyArc( 3, 1, 6, 8), EnemyArc(-8, 3,24,10), EnemyArc(-7, 3,31, 9), EnemyArc(-2, 3,23, 8), EnemyArc( 3,-3, 7, 8)],
            [EnemyArc( 3, 1, 7, 7), EnemyArc(-7, 1,26, 8), EnemyArc(-7, 2, 0, 8), EnemyArc(-4, 2,25, 8), EnemyArc( 3,-3, 8, 9)]
        ]),
        // Enemy 1 (Original long cloakable cruiser)
        EnemyDefinition(index: 1, name: "ROMULAN CLOAKER", arcCount: 5, baseAngles: [
            [EnemyArc( 3, 1, 3, 9), EnemyArc(-5, 9,21, 9), EnemyArc(-4, 8,28, 9), EnemyArc( 0, 4,20, 8), EnemyArc( 0,-4, 4, 8)],
            [EnemyArc( 2, 2, 4, 9), EnemyArc(-6, 8,22, 9), EnemyArc(-5, 7,30, 8), EnemyArc(-1, 3,22, 7), EnemyArc( 1,-4, 5, 8)],
            [EnemyArc( 2, 2, 5, 8), EnemyArc(-7, 6,23, 8), EnemyArc(-6, 6,31, 8), EnemyArc(-1, 3,22, 8), EnemyArc( 2,-4, 6, 8)],
            [EnemyArc( 2, 2, 6, 8), EnemyArc(-9, 5,24,10), EnemyArc(-8, 5,31, 9), EnemyArc(-2, 3,23, 8), EnemyArc( 3,-3, 7, 8)],
            [EnemyArc( 1, 3, 7, 7), EnemyArc(-9, 3,26, 8), EnemyArc(-8, 3, 0, 8), EnemyArc(-4, 2,25, 8), EnemyArc( 3,-3, 8, 9)]
        ]),
        // Enemy 2 (2022 Viper)
        EnemyDefinition(index: 2, name: "VIPER INTERCEPTOR", arcCount: 5, baseAngles: [
            [EnemyArc( 3,-1, 4, 8), EnemyArc(-4, 6,21, 8), EnemyArc(-3, 4,29, 7), EnemyArc( 0,-5, 4, 4), EnemyArc(-1,-4, 8, 3)],
            [EnemyArc( 3,-1, 5, 8), EnemyArc(-4, 5,21, 8), EnemyArc(-3, 4,30, 6), EnemyArc( 1,-5, 5, 4), EnemyArc( 0,-5, 9, 4)],
            [EnemyArc( 3,-1, 5, 9), EnemyArc(-5, 4,23, 7), EnemyArc(-4, 3,31, 6), EnemyArc( 3,-2,22, 4), EnemyArc( 1,-5, 9, 4)],
            [EnemyArc( 2, 0, 6, 9), EnemyArc(-6, 4,23, 8), EnemyArc(-5, 3,31, 6), EnemyArc( 3,-4, 8, 4), EnemyArc( 2,-5,12, 4)],
            [EnemyArc( 2, 1, 7, 8), EnemyArc(-7, 2,26, 8), EnemyArc(-6, 1, 1, 7), EnemyArc( 4,-4, 8, 5), EnemyArc( 3,-4,12, 4)]
        ]),
        // Enemy 3 (2022 Cloakable Stingray)
        EnemyDefinition(index: 3, name: "PHANTOM STALKER", arcCount: 5, baseAngles: [
            [EnemyArc( 2,-2, 3,11), EnemyArc(-2, 8,19,11), EnemyArc(-2, 6,30, 5), EnemyArc(-1, 3,21, 7), EnemyArc( 0,-4, 4, 9)],
            [EnemyArc( 3,-1, 5,10), EnemyArc(-5, 6,21,11), EnemyArc(-4, 4,31, 6), EnemyArc(-1, 3,22, 7), EnemyArc( 1,-4, 5, 8)],
            [EnemyArc( 4, 0, 7, 9), EnemyArc(-7, 3,24, 9), EnemyArc(-6, 2, 0, 7), EnemyArc(-2, 2,23, 7), EnemyArc( 2,-4, 6, 9)],
            [EnemyArc( 3, 1, 7,10), EnemyArc(-7, 4,24, 9), EnemyArc(-6, 3, 0, 6), EnemyArc(-2, 3,23, 8), EnemyArc( 3,-3, 7, 8)],
            [EnemyArc( 3, 0, 7,11), EnemyArc(-7, 4,23,11), EnemyArc(-6, 3, 2, 5), EnemyArc(-4, 2,25, 8), EnemyArc( 3,-3, 8, 9)]
        ]),
        // Enemy 4 (2022 Crescent)
        EnemyDefinition(index: 4, name: "CRESCENT CORSAIR", arcCount: 5, baseAngles: [
            [EnemyArc( 1,-5, 1,11), EnemyArc( 4, 5,12,11), EnemyArc(-6, 2,23, 9), EnemyArc(-1, 3,21, 7), EnemyArc( 0,-4, 4, 9)],
            [EnemyArc( 2,-4, 2,10), EnemyArc( 4, 5,12,11), EnemyArc(-6, 2,23,10), EnemyArc(-1, 3,22, 7), EnemyArc( 1,-4, 5, 8)],
            [EnemyArc( 3,-4, 3, 9), EnemyArc( 4, 5,12,11), EnemyArc(-6, 2,23,11), EnemyArc(-2, 2,23, 7), EnemyArc( 2,-4, 6, 9)],
            [EnemyArc( 4,-3, 4,10), EnemyArc( 2, 6,14,11), EnemyArc(-6, 0,25,10), EnemyArc(-2, 3,23, 8), EnemyArc( 3,-3, 7, 8)],
            [EnemyArc( 4,-3, 4,10), EnemyArc( 2, 6,14,11), EnemyArc(-6, 0,25,10), EnemyArc(-4, 2,25, 8), EnemyArc( 3,-3, 8, 9)]
        ]),
        // Enemy 5 (2022 6-arc Cloakable Dreadnought)
        EnemyDefinition(index: 5, name: "DREADNOUGHT", arcCount: 6, baseAngles: [
            [EnemyArc( 3, 3,21, 7), EnemyArc(-1, 0,31, 3), EnemyArc( 4,-4, 4, 9), EnemyArc(-5, 3,21, 7), EnemyArc(-4,-4, 4, 9), EnemyArc( 0,-3, 7, 3)],
            [EnemyArc( 3, 4,22, 7), EnemyArc(-1,-1, 1, 3), EnemyArc( 5,-3, 5, 8), EnemyArc(-5, 3,22, 7), EnemyArc(-3,-4, 5, 8), EnemyArc( 1,-3, 9, 3)],
            [EnemyArc( 1, 4,23, 7), EnemyArc(-1,-1, 1, 3), EnemyArc( 5,-2, 6, 9), EnemyArc(-6, 1,23, 7), EnemyArc(-2,-5, 6, 9), EnemyArc( 1,-3, 8, 3)],
            [EnemyArc( 1, 4,23, 8), EnemyArc( 0, 0, 1, 2), EnemyArc( 6,-2, 7, 8), EnemyArc(-5, 1,23, 8), EnemyArc( 0,-5, 7, 8), EnemyArc( 2,-3,11, 3)],
            [EnemyArc(-1, 5,25, 8), EnemyArc( 0, 0, 1, 2), EnemyArc( 6, 0, 8, 9), EnemyArc(-6, 0,25, 8), EnemyArc( 1,-5, 8, 9), EnemyArc( 3,-3,11, 3)]
        ])
    ]

    /// Pre-expanded 32-angle cache for all 6 enemy definitions.
    public static let allExpanded: [[[EnemyArc]]] = enemies.map { $0.expandAll32Angles() }

    /// Walks pixels along a single circle arc, matching `plot_segment` (lines 2522–2566).
    public static func traceArcPixels(
        centerX: Int, centerY: Int,
        startX: Int, startY: Int,
        startAngle: UInt8, length: Int,
        angleStep: Int = 1,
        boundaryCheck: Bool = false
    ) -> [(Int, Int)] {
        var x = startX
        var y = startY
        var ang = Int(startAngle & 31)
        var pts: [(Int, Int)] = []
        pts.reserveCapacity(length)
        for _ in 0..<length {
            let wx = x & 0xFF
            let wy = y & 0xFF
            if !boundaryCheck || (abs(wx - centerX) < 32 && abs(wy - centerY) < 32) {
                pts.append((wx, wy))
            }
            x += Int(Math6502.segmentAngleToXDeltas[ang])
            y += Int(Math6502.segmentAngleToYDeltas[ang])
            ang = (ang + angleStep) & 31
        }
        return pts
    }

    // MARK: - Frontiers 128-Star Globe Tables (lines 9185–9199, 9574–9615)

    public static let frontierXDeltas: [UInt8] = [
        4,0,4,4,1,3,3,2,2,4,2,1,3,3,1,3,2,0,3,3,0,2,2,1,1,1,1,1,1,1,0,1
    ]

    public static let frontierStarPositionsY: [UInt8] = [
        0x80, 0x78, 0x7D, 0x83, 0x88, 0x70, 0x90, 0x73,
        0x8D, 0x7B, 0x85, 0x69, 0x97, 0x6E, 0x92, 0x79,
        0x87, 0x62, 0x9E, 0x6A, 0x96, 0x5B, 0x77, 0x89,
        0xA5, 0x66, 0x9A, 0x56, 0x75, 0x8B, 0xAA, 0x62,
        0x9E, 0x50, 0xB0, 0x74, 0x8C, 0x5F, 0xA1, 0x4C,
        0xB4, 0x73, 0x8D, 0x5C, 0xA4, 0x49, 0xB7, 0x72,
        0x8E, 0x5A, 0xA6, 0x46, 0xBA, 0x71, 0x8F, 0x59,
        0xA7, 0x45, 0xBB, 0x58, 0x71, 0x8F, 0xA8, 0x44,
        0xBC, 0x58, 0x71, 0x8F, 0xA8, 0x45, 0xBB, 0x59,
        0xA7, 0x71, 0x8F, 0x46, 0xBA, 0x5A, 0xA6, 0x72,
        0x8E, 0x49, 0xB7, 0x5C, 0xA4, 0x73, 0x8D, 0x4C,
        0xB4, 0x5F, 0xA1, 0x74, 0x8C, 0x50, 0xB0, 0x62,
        0x9E, 0x56, 0x75, 0x8B, 0xAA, 0x66, 0x9A, 0x5B,
        0x77, 0x89, 0xA5, 0x6A, 0x96, 0x62, 0x9E, 0x79,
        0x87, 0x6E, 0x92, 0x69, 0x97, 0x7B, 0x85, 0x73,
        0x8D, 0x70, 0x90, 0x78, 0x7D, 0x83, 0x88, 0x80
    ]

    public static let frontierStarPositionsX: [UInt8] = {
        var xs: [UInt8] = []
        xs.reserveCapacity(128)
        var a: UInt8 = 0x5E
        xs.append(a)
        for y in stride(from: 31, through: 0, by: -1) {
            a = a &+ frontierXDeltas[y]
            xs.append(a)
            xs.append(a)
        }
        for y in 0..<32 {
            a = a &+ frontierXDeltas[y]
            xs.append(a)
            xs.append(a)
            if xs.count >= 128 { break }
        }
        // lines 9190–9198 produce 1 + 32*2 + 32*2 = 129 bytes in memory; first 128 are used
        return Array(xs.prefix(128))
    }()
}
