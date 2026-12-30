@testable import SkirmishEngine

/// Builds a map from text. "." is open ground, "1" to "8" is ground at that
/// height, "-" is a half-height wall, "#" a one-level wall and "H" a wall of
/// three levels. Any other letter is open ground that `at` can look up.
struct Board {
    let rows: [[Character]]
    let map: GameMap

    init(_ text: String..., spawns: [[Coord]] = [[], []]) {
        let rows = text.map(Array.init)
        self.rows = rows
        map = GameMap(width: rows[0].count, height: rows.count, tiles: rows.flatMap { $0 }.map {
            if let level = $0.wholeNumberValue { return .platform(level) }
            switch $0 {
            case "-": return .lowWall
            case "#": return .wall
            case "H": return Tile(.wall, obstacleHeight: 6, cover: .full, isPassable: false)
            default: return .grass
            }
        }, spawns: spawns)
    }

    func at(_ letter: Character) -> Coord {
        let y = rows.firstIndex { $0.contains(letter) }!
        return Coord(rows[y].firstIndex(of: letter)!, y)
    }

    func sees(_ a: Character = "a", _ b: Character = "b") -> Bool {
        map.hasLineOfSight(from: at(a), to: at(b))
    }

    /// A match on this board, with one unit per letter: "a", "b"… for the first
    /// side and "x", "y"… for the second.
    func match(
        _ first: [UnitKind], _ second: [UnitKind],
        objective: Objective = .elimination, seed: UInt64 = 1
    ) throws -> GameState {
        var map = map
        map.spawns = [
            first.indices.map { at(Array("abcde")[$0]) }, second.indices.map { at(Array("xyzuv")[$0]) },
        ]
        return try GameState(
            players: [.init(name: "One", squad: first), .init(name: "Two", squad: second)],
            map: map, objective: objective, random: SeededRandom(seed: seed))
    }
}

/// Finds a seed whose first two dice add up to `sum`.
func seed(rolling sum: Int) -> UInt64 {
    (1...).first { seed in
        var random = SeededRandom(seed: seed)
        return Int.random(in: 1...6, using: &random) + Int.random(in: 1...6, using: &random) == sum
    }!
}

let one = 0, two = 100 // BattleUnit ids of the first unit on each side.
