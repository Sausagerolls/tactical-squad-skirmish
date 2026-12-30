/// What one player is allowed to know. This is all that a screen, or another
/// device in a LAN match, ever receives.
public struct PlayerView: Codable, Sendable, Equatable, TileSource {
    public let side: Side
    /// By `Side.rawValue`.
    public let names: [String]
    public let turn: Int
    public let activeSide: Side
    public let ap: Int
    public let width: Int
    public let height: Int
    /// Row by row. Nil means not explored yet.
    public let tiles: [Tile?]
    /// Tiles in sight now. Other explored tiles are drawn dimmed.
    public let visible: Set<Coord>
    /// Start tiles by `Side.rawValue`.
    public let spawns: [[Coord]]
    /// Own units, defeated ones included.
    public let ownUnits: [BattleUnit]
    /// Only the enemies in sight now.
    public let enemies: [BattleUnit]
    public let objective: Objective
    public let attackOptions: [AttackOption]
    /// Own units that can use the objective now.
    public let interactors: Set<Int>
    public let log: [LogEntry]
    public let result: MatchResult?

    public var isMyTurn: Bool { activeSide == side && result == nil }

    public func tile(at coord: Coord) -> Tile? {
        guard coord.x >= 0, coord.y >= 0, coord.x < width, coord.y < height else { return nil }
        return tiles[coord.y * width + coord.x]
    }

    public func apAvailable(to unit: BattleUnit) -> Int {
        isMyTurn ? min(ap, Rules.apPerUnit - unit.apSpent) : 0
    }

    /// Every tile that the unit can move to now, over ground that the player knows.
    public func moves(for unit: BattleUnit) -> [Coord: MoveOption] {
        let budget = apAvailable(to: unit) * unit.stats.movePerAP
        guard budget > 0, unit.isAlive else { return [:] }
        let friends = Set(ownUnits.filter(\.isAlive).map(\.position))
        return Movement.paths(
            from: unit.position, points: budget, in: self, blocked: Set(enemies.map(\.position))
        )
        .filter { !friends.contains($0.key) }
        .mapValues { MoveOption(path: $0.path, ap: Movement.ap(forPoints: $0.points, kind: unit.kind)) }
    }
}

extension GameState {
    public func view(for side: Side) -> PlayerView {
        let player = players[side.rawValue]
        let visible = visibleTiles(for: side)
        let enemies = livingUnits(of: side.opponent)
            .filter { visible.contains($0.position) }
        let canAct = side == activeSide && result == nil
        let actors = canAct ? livingUnits(of: side) : []
        return PlayerView(
            side: side,
            names: players.map(\.name),
            turn: turn,
            activeSide: activeSide,
            ap: player.ap,
            width: map.width,
            height: map.height,
            tiles: map.tiles.enumerated().map { player.explored.contains($0) ? $1 : nil },
            visible: visible,
            spawns: map.spawns,
            ownUnits: units.filter { $0.side == side },
            enemies: enemies,
            objective: objective,
            attackOptions: actors.flatMap { attackOptions(for: $0, enemies: enemies) },
            interactors: Set(actors.filter(canInteract).map(\.id)),
            log: player.log,
            result: result
        )
    }
}
