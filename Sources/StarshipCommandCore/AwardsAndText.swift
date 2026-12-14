// Star-Fleet debriefing verdict, original 1983/2022 BCD+binary secret bonus quirk,
// 2022 career-length & outcome awards (Graham Nelson), and top-8 Star-Fleet Records.

import Foundation

public enum StarFleetEmotion: Int, Sendable, CaseIterable {
    case furious = 1        // < 40 (retired)
    case displeased = 2     // 40..59 (retired)
    case disappointedRetired = 3 // 60..79 (retired)
    case disappointedAllowed = 4 // 80..139 (allowed)
    case satisfied = 5      // 140..259
    case pleased = 6        // 260..399
    case impressed = 7      // 400..599
    case delighted = 8      // 600+

    public var word: String {
        switch self {
        case .furious: return "furious"
        case .displeased: return "displeased"
        case .disappointedRetired, .disappointedAllowed: return "disappointed"
        case .satisfied: return "satisfied"
        case .pleased: return "pleased"
        case .impressed: return "impressed"
        case .delighted: return "delighted"
        }
    }

    public var allowedAnotherCommand: Bool {
        rawValue >= 4
    }
}

public struct CommandDebrief: Sendable, Equatable {
    public let commandNumber: Int
    public let escapeCapsuleLaunched: Bool
    public let escapeCapsuleDestroyed: Bool
    public let totalScore: Int
    public let commandScore: Int
    public let emotion: StarFleetEmotion?
    public let allowedAnotherCommand: Bool
    public let careerAdjective: String?
    public let careerOutcome: String?
    public let starshipType: Int

    public var survived: Bool {
        escapeCapsuleLaunched && !escapeCapsuleDestroyed
    }

    public var statusLines: [String] {
        var lines: [String] = []
        if !escapeCapsuleLaunched {
            lines.append("No escape capsule was launched")
            lines.append("before the starship exploded.")
        } else if escapeCapsuleDestroyed {
            lines.append("An escape capsule was launched")
            lines.append("but collided with an enemy ship.")
        } else {
            lines.append("An escape capsule was launched")
            lines.append("and returned safely from the combat zone.")
        }
        return lines
    }

    public var experienceText: String {
        if commandNumber <= 1 {
            return "Your official combat experience rating is now recorded as \(totalScore)."
        }
        return "Your official combat experience rating is now recorded as \(totalScore), having just gained \(commandScore)."
    }

    public var authoritiesText: String? {
        guard let emotion else { return nil }
        if emotion.allowedAnotherCommand {
            let conj = emotion == .disappointedAllowed ? "but" : "and"
            return "After your performance on this command the Star-Fleet authorities are said to be \"\(emotion.word)\" \(conj) they allow you the command of another starship."
        }
        return "After your performance on this command the Star-Fleet authorities are said to be \"\(emotion.word)\" and they retire you from active service."
    }

    public var awardText: String? {
        guard let adj = careerAdjective, let out = careerOutcome else { return nil }
        return "After reviewing your \(adj) career, Star-Fleet \(out)."
    }
}

public enum AwardsEvaluator {
    // Thresholds * 20 in `judge_player` (lines 7855–7867)
    private static let emotionThresholds: [UInt8] = [2, 3, 4, 7, 13, 20, 30]

    // BCD thresholds from `award_thresholds_low/high` (lines 8138–8161)
    private static let awardThresholds: [Int] = [0, 20, 50, 100, 200, 300, 400, 500, 750, 1000]

    private static let dieOutcomes: [String] = [
        "list your name on the Pluto monument",
        "mention you in a tri-vi broadcast",
        "award you the Order of the Badger",
        "award you the Order of the Lion, Second Class",
        "award you the Order of the Lion, First Class",
        "award you the Order of the Lion, First Class, with Oak Leaves",
        "award you the Order of the Lion, First Class, with Oak Leaves and Crossed Blasters",
        "put your face on recruiting posters",
        "build a statue of you on Mars",
        "rename the Academy after you"
    ]

    private static let escapeOutcomes: [String] = [
        "court-martial you for cowardice",
        "demote you to worker grade",
        "retrain you as a gardener",
        "assign you to planning staff",
        "grant you a full pension",
        "promote you to Commodore",
        "promote you to Rear-Admiral",
        "promote you to Admiral",
        "promote you to Grand Admiral",
        "elect you President of the Solar Federation"
    ]

    public static func careerAdjective(commandNumber: Int) -> String {
        switch commandNumber {
        case ...1: return "all-too-brief"
        case 2: return "short"
        case 3, 4: return "fairly short"
        case 5, 6: return "fairly long"
        case 7, 8, 9: return "long"
        default: return "distinguished"
        }
    }

    /// Exact port of `judge_player` (`calculate_and_print_emotion`, lines 7988–8021),
    /// preserving the original binary `0..$3F` addition to the BCD command score.
    public static func evaluateEmotion(commandScore: Int, bonusByte: UInt8) -> StarFleetEmotion {
        let bcd = Math6502.toBCD(commandScore)
        if bcd.high > 0 {
            return .delighted
        }
        let bonus = bonusByte & 0x3F
        let sumLow = UInt16(bcd.low) + UInt16(bonus)
        let lo = UInt8(sumLow & 0xFF)
        let hi = bcd.mid &+ (sumLow > 0xFF ? 1 : 0)
        // 5 right shifts = divide 16-bit value by 32 (Wait: 6502 shifts BCD bytes right 5 times!)
        let combined = (UInt16(hi) << 8) | UInt16(lo)
        let scaled = UInt8((combined >> 5) & 0xFF)

        var idx = 1
        for thresh in emotionThresholds {
            if scaled < thresh { break }
            idx += 1
        }
        return StarFleetEmotion(rawValue: idx) ?? .delighted
    }

    public static func awardOutcome(totalScore: Int, escapedAlive: Bool) -> String {
        var tier = 0
        for (i, threshold) in awardThresholds.enumerated() where totalScore >= threshold {
            tier = i
        }
        return escapedAlive ? escapeOutcomes[tier] : dieOutcomes[tier]
    }

    public static func buildDebrief(
        commandNumber: Int,
        starshipType: Int,
        escapeCapsuleLaunched: Bool,
        escapeCapsuleDestroyed: Bool,
        totalScore: Int,
        previousTotalScore: Int,
        bonusByte: UInt8
    ) -> CommandDebrief {
        let commandScore = max(0, totalScore - previousTotalScore)
        let survived = escapeCapsuleLaunched && !escapeCapsuleDestroyed
        var emotion: StarFleetEmotion? = nil
        var allowed = survived
        if survived {
            let e = evaluateEmotion(commandScore: commandScore, bonusByte: bonusByte)
            emotion = e
            allowed = e.allowedAnotherCommand
        }
        let adj = allowed ? nil : careerAdjective(commandNumber: commandNumber)
        let outcome = allowed ? nil : awardOutcome(totalScore: totalScore, escapedAlive: survived)
        return CommandDebrief(
            commandNumber: commandNumber,
            escapeCapsuleLaunched: escapeCapsuleLaunched,
            escapeCapsuleDestroyed: escapeCapsuleDestroyed,
            totalScore: totalScore,
            commandScore: commandScore,
            emotion: emotion,
            allowedAnotherCommand: allowed,
            careerAdjective: adj,
            careerOutcome: outcome,
            starshipType: starshipType
        )
    }
}

// MARK: - Star-Fleet Records (Top 8 High Scores)

public struct RecordEntry: Codable, Equatable, Sendable {
    public var name: String
    public var score: Int

    public init(name: String, score: Int) {
        self.name = String(name.prefix(13))
        self.score = score
    }
}

public struct StarFleetRecords: Codable, Sendable {
    public static let maxEntries = 8
    public var entries: [RecordEntry] = []

    public init(entries: [RecordEntry] = []) {
        self.entries = Array(entries.prefix(Self.maxEntries))
    }

    public func qualifies(score: Int) -> Bool {
        guard score > 0 else { return false }
        if entries.count < Self.maxEntries { return true }
        return score >= (entries.last?.score ?? 0)
    }

    @discardableResult
    public mutating func insert(name: String, score: Int) -> Int? {
        guard score > 0 else { return nil }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let clean = String((trimmed.isEmpty ? "CAPTAIN" : trimmed).prefix(13))
        var idx = entries.count
        for (i, entry) in entries.enumerated() {
            if score >= entry.score {
                idx = i
                break
            }
        }
        guard idx < Self.maxEntries else { return nil }
        entries.insert(RecordEntry(name: clean, score: score), at: idx)
        if entries.count > Self.maxEntries {
            entries.removeLast(entries.count - Self.maxEntries)
        }
        return idx
    }

    public static func defaultURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("StarshipCommand", isDirectory: true)
            .appendingPathComponent("records.json")
    }

    public static func load(from url: URL? = defaultURL()) -> StarFleetRecords {
        guard let url, let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(StarFleetRecords.self, from: data) else {
            return StarFleetRecords()
        }
        return decoded
    }

    public func save(to url: URL? = defaultURL()) {
        guard let url else { return }
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(self) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
