public struct RollModifier: Codable, Sendable, Equatable {
    public enum Reason: String, Codable, Sendable {
        case lowCover, fullCover, highGround, lowGround
    }

    public let reason: Reason
    /// Added to the dice total.
    public let value: Int
}

/// An attack that a unit can make now, with its odds.
public struct AttackOption: Codable, Sendable, Equatable {
    public let attackerID: Int
    public let targetID: Int
    public let modifiers: [RollModifier]
    public let threshold: Int

    /// Rolls out of 36 that hit.
    public var hitsIn36: Int {
        (1...6).reduce(0) { count, a in
            count + (1...6).count { b in
                Combat.outcome(dice: [a, b], modifiers: modifiers, threshold: threshold) != .miss
            }
        }
    }

    public var hitPercent: Int { (hitsIn36 * 100 + 18) / 36 }
}

public struct AttackReport: Codable, Sendable, Equatable {
    public enum Outcome: String, Codable, Sendable { case miss, hit, crit }

    /// Nil when the player who receives the report cannot see the attacker.
    public internal(set) var attacker: UnitLabel?
    public let target: UnitLabel
    public let dice: [Int]
    public let modifiers: [RollModifier]
    public let threshold: Int
    public let outcome: Outcome
    public let damage: Int

    public var total: Int { dice.reduce(0, +) + modifiers.reduce(0) { $0 + $1.value } }
}

enum Combat {
    /// Two sixes always hit for critical damage. Two ones always miss.
    static func outcome(
        dice: [Int], modifiers: [RollModifier], threshold: Int
    ) -> AttackReport.Outcome {
        switch dice.reduce(0, +) {
        case 12: return .crit
        case 2: return .miss
        case let sum:
            return sum + modifiers.reduce(0) { $0 + $1.value } >= threshold ? .hit : .miss
        }
    }

    static func modifiers(from attacker: Coord, to target: Coord, in map: GameMap) -> [RollModifier] {
        var modifiers: [RollModifier] = []
        switch cover(of: target, from: attacker, in: map) {
        case .none: break
        case .low: modifiers.append(.init(reason: .lowCover, value: -1))
        case .full: modifiers.append(.init(reason: .fullCover, value: -2))
        }
        let climb = (map.tile(at: attacker)?.elevation ?? 0) - (map.tile(at: target)?.elevation ?? 0)
        if climb > 0 { modifiers.append(.init(reason: .highGround, value: 1)) }
        if climb < 0 { modifiers.append(.init(reason: .lowGround, value: -1)) }
        return modifiers
    }

    /// The best cover beside the target that faces the attacker. A side faces the
    /// attacker when the shot comes from within about 63 degrees of it.
    static func cover(of target: Coord, from attacker: Coord, in map: GameMap) -> Tile.Cover {
        let dx = attacker.x - target.x, dy = attacker.y - target.y
        var sides: [Coord] = []
        if dx != 0, abs(dx) * 2 >= abs(dy) { sides.append(Coord(target.x + dx.signum(), target.y)) }
        if dy != 0, abs(dy) * 2 >= abs(dx) { sides.append(Coord(target.x, target.y + dy.signum())) }
        return sides.compactMap { map.tile(at: $0)?.cover }.max() ?? .none
    }
}
