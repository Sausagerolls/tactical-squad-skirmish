public enum Side: Int, Codable, Sendable, CaseIterable {
    case first, second

    public var opponent: Side { self == .first ? .second : .first }
}

public enum UnitKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case scout, rifleman, breacher, sniper, heavy

    public var id: String { rawValue }

    public struct Stats: Sendable {
        public let name: String
        public let summary: String
        public let cost: Int
        public let maxHealth: Int
        /// Vision radius in tiles.
        public let sight: Int
        /// Movement points bought by one AP.
        public let movePerAP: Int
        public let attackAP: Int
        /// Maximum attack distance in tiles.
        public let range: Int
        /// Lowest total on two dice that hits, before modifiers.
        public let threshold: Int
        public let damage: Int
        public let critDamage: Int
    }

    public var stats: Stats {
        switch self {
        case .scout:
            Stats(name: "Scout", summary: "Fast, with the longest sight. Finds targets for others.",
                  cost: 20, maxHealth: 3, sight: 9, movePerAP: 3,
                  attackAP: 2, range: 5, threshold: 8, damage: 1, critDamage: 2)
        case .rifleman:
            Stats(name: "Rifleman", summary: "Reliable at medium range.",
                  cost: 25, maxHealth: 4, sight: 7, movePerAP: 2,
                  attackAP: 2, range: 7, threshold: 7, damage: 2, critDamage: 3)
        case .breacher:
            Stats(name: "Breacher", summary: "Tough and deadly up close.",
                  cost: 25, maxHealth: 5, sight: 6, movePerAP: 2,
                  attackAP: 2, range: 3, threshold: 6, damage: 3, critDamage: 5)
        case .sniper:
            Stats(name: "Sniper", summary: "Shoots farther than it sees. Needs a spotter.",
                  cost: 35, maxHealth: 3, sight: 8, movePerAP: 2,
                  attackAP: 3, range: 12, threshold: 7, damage: 3, critDamage: 5)
        case .heavy:
            Stats(name: "Heavy", summary: "Slow, hard to bring down, hits hard.",
                  cost: 35, maxHealth: 7, sight: 6, movePerAP: 1,
                  attackAP: 2, range: 6, threshold: 7, damage: 3, critDamage: 4)
        }
    }
}

public struct BattleUnit: Codable, Sendable, Equatable, Identifiable {
    public let id: Int
    public let side: Side
    public let kind: UnitKind
    public let name: String
    public internal(set) var position: Coord
    /// 0 means defeated.
    public internal(set) var health: Int
    /// AP that this unit used this turn.
    public internal(set) var apSpent = 0

    public var isAlive: Bool { health > 0 }
    public var stats: UnitKind.Stats { kind.stats }
}

public enum Rules {
    public static let squadCap = 100
    public static let maxSquadSize = 5
    /// AP pool that the whole squad shares each turn.
    public static let apPerTurn = 10
    /// The side that starts gets less on its first turn, to offset going first.
    public static let openingAP = 6
    /// The most AP that one unit may use per turn.
    public static let apPerUnit = 4
    public static let interactAP = 2
    public static let hillGoal = 3
    public static let sabotageGoal = 3

    public static func isValidSquad(_ squad: [UnitKind]) -> Bool {
        (1...maxSquadSize).contains(squad.count) && cost(of: squad) <= squadCap
    }

    public static func cost(of squad: [UnitKind]) -> Int {
        squad.reduce(0) { $0 + $1.stats.cost }
    }
}
