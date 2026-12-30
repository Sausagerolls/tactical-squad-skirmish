/// Names a unit in the log, also after it is defeated or out of sight.
public struct UnitLabel: Codable, Sendable, Equatable {
    public let id: Int
    public let side: Side
    public let kind: UnitKind
    public let name: String

    init(_ unit: BattleUnit) {
        id = unit.id
        side = unit.side
        kind = unit.kind
        name = unit.name
    }
}

public struct MatchResult: Codable, Sendable, Equatable {
    public enum Reason: String, Codable, Sendable { case elimination, objective, surrender }

    public let winner: Side
    public let reason: Reason
}

public enum GameEvent: Codable, Sendable, Equatable {
    case turnStarted(side: Side)
    /// Start tile first. An opponent gets only the tiles that they could see.
    case unitMoved(unit: UnitLabel, path: [Coord])
    case enemySpotted(unit: UnitLabel)
    case attack(AttackReport)
    case unitDefeated(unit: UnitLabel)
    case hillHeld(side: Side, turns: Int)
    case payloadTaken(side: Side)
    case payloadDropped
    case deviceDamaged(owner: Side, damage: Int)
    case matchEnded(MatchResult)
}

public struct LogEntry: Codable, Sendable, Equatable {
    public let turn: Int
    public let event: GameEvent
}
