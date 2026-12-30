public enum PlayerAction: Codable, Sendable, Equatable {
    /// Each tile to enter, in order, without the start tile.
    case move(unitID: Int, path: [Coord])
    case attack(unitID: Int, targetID: Int)
    case interact(unitID: Int)
    case endTurn
    case surrender
}

public enum RuleError: Error, Equatable, Sendable {
    case matchOver, notYourTurn, noSuchUnit, notEnoughAP, invalidPath, invalidTarget, nothingToInteract
    case invalidSquad
}

public struct PlayerSetup: Codable, Sendable, Equatable {
    public var name: String
    public var squad: [UnitKind]

    public init(name: String, squad: [UnitKind]) {
        self.name = name
        self.squad = squad
    }
}

/// The full truth about a match. Screens and other devices get a `PlayerView`
/// instead, because this holds hidden units and the dice generator.
public struct GameState: Codable, Sendable, Equatable {
    struct Player: Codable, Sendable, Equatable {
        let name: String
        var ap = 0
        /// Indexes into `map.tiles` that this player has seen.
        var explored: Set<Int> = []
        /// Holds only what this player was able to see when it happened.
        var log: [LogEntry] = []
    }

    let map: GameMap
    var players: [Player]
    var units: [BattleUnit]
    var objective: Objective
    var random: SeededRandom
    public internal(set) var turn = 1
    public internal(set) var activeSide = Side.first
    public internal(set) var result: MatchResult?

    public init(players: [PlayerSetup], objective kind: ObjectiveKind, seed: UInt64) throws {
        var random = SeededRandom(seed: seed)
        let (map, objective) = MapGenerator.generate(objective: kind, using: &random)
        try self.init(players: players, map: map, objective: objective, random: random)
    }

    init(players: [PlayerSetup], map: GameMap, objective: Objective, random: SeededRandom) throws {
        guard players.count == 2,
              zip(players, map.spawns).allSatisfy({
                  Rules.isValidSquad($0.squad) && $0.squad.count <= $1.count
              })
        else { throw RuleError.invalidSquad }
        self.map = map
        self.objective = objective
        self.random = random
        self.players = players.map { Player(name: $0.name) }

        let names = [["Ash", "Birch", "Cedar", "Elm", "Rowan"], ["Flint", "Slate", "Onyx", "Jasper", "Marl"]]
        units = Side.allCases.flatMap { side in
            players[side.rawValue].squad.enumerated().map { i, kind in
                BattleUnit(id: side.rawValue * 100 + i, side: side, kind: kind,
                     name: names[side.rawValue][i],
                     position: map.spawns[side.rawValue][i], health: kind.stats.maxHealth)
            }
        }
        for side in Side.allCases { explore(side) }
        self.players[0].ap = Rules.openingAP
        record(.turnStarted(side: .first))
    }

    // MARK: - Queries

    func livingUnits(of side: Side) -> [BattleUnit] {
        units.filter { $0.side == side && $0.isAlive }
    }

    func visibleTiles(for side: Side) -> Set<Coord> {
        livingUnits(of: side).reduce(into: []) {
            $0.formUnion(map.visibleTiles(from: $1.position, sight: $1.stats.sight))
        }
    }

    func visibleEnemies(of side: Side) -> [BattleUnit] {
        let visible = visibleTiles(for: side)
        return livingUnits(of: side.opponent).filter { visible.contains($0.position) }
    }

    func apAvailable(to unit: BattleUnit) -> Int {
        min(players[unit.side.rawValue].ap, Rules.apPerUnit - unit.apSpent)
    }

    /// Any unit of the squad may spot the target, but the attacker needs its own line to it.
    func attackOptions(for unit: BattleUnit, enemies: [BattleUnit]) -> [AttackOption] {
        guard apAvailable(to: unit) >= unit.stats.attackAP else { return [] }
        return enemies.filter {
            unit.position.distance(to: $0.position) <= unit.stats.range
                && map.hasLineOfSight(from: unit.position, to: $0.position)
        }.map {
            AttackOption(
                attackerID: unit.id, targetID: $0.id,
                modifiers: Combat.modifiers(from: unit.position, to: $0.position, in: map),
                threshold: unit.stats.threshold
            )
        }
    }

    func canInteract(_ unit: BattleUnit) -> Bool {
        guard apAvailable(to: unit) >= Rules.interactAP else { return false }
        switch objective {
        case .elimination, .kingOfTheHill:
            return false
        case .extraction(let payload):
            return payload.carrierID == nil && unit.position.distance(to: payload.position) <= 1
        case .sabotage(let sabotage):
            return unit.position.distance(to: sabotage.devices[unit.side.opponent.rawValue]) <= 1
        }
    }

    // MARK: - Actions

    /// Checks and applies an action. When it throws, the state is unchanged.
    public mutating func apply(_ action: PlayerAction, by side: Side) throws {
        guard result == nil else { throw RuleError.matchOver }
        if action == .surrender { return end(winner: side.opponent, reason: .surrender) }
        guard side == activeSide else { throw RuleError.notYourTurn }

        switch action {
        case .move(let id, let path): try move(unitIndex(id, side), along: path)
        case .attack(let id, let targetID): try attack(unitIndex(id, side), targetID: targetID)
        case .interact(let id): try interact(unitIndex(id, side))
        case .endTurn: endTurn()
        case .surrender: break
        }
    }

    private func unitIndex(_ id: Int, _ side: Side) throws -> Int {
        guard let index = units.firstIndex(where: { $0.id == id && $0.side == side && $0.isAlive })
        else { throw RuleError.noSuchUnit }
        return index
    }

    private mutating func spend(_ ap: Int, unit index: Int) {
        units[index].apSpent += ap
        players[units[index].side.rawValue].ap -= ap
    }

    private mutating func move(_ index: Int, along path: [Coord]) throws {
        let unit = units[index]
        let side = unit.side
        let friends = Set(livingUnits(of: side).map(\.position))
        let enemies = Set(livingUnits(of: side.opponent).map(\.position))
        var seen = Set(visibleEnemies(of: side).map(\.id))
        let seenPositions = Set(units.filter { seen.contains($0.id) }.map(\.position))

        // Check the whole plan against what the player knows.
        guard let last = path.last, !friends.contains(last) else { throw RuleError.invalidPath }
        var costs: [Int] = []
        var previous = unit.position
        for coord in path {
            guard map.contains(coord), players[side.rawValue].explored.contains(map.index(coord)),
                  !seenPositions.contains(coord),
                  let cost = Movement.stepCost(from: previous, to: coord, in: map)
            else { throw RuleError.invalidPath }
            costs.append((costs.last ?? 0) + cost)
            previous = coord
        }
        guard Movement.ap(forPoints: costs.last!, kind: unit.kind) <= apAvailable(to: unit)
        else { throw RuleError.notEnoughAP }

        // Walk until something unexpected happens. A unit can pass a friend but not stop on one.
        let watched = visibleTiles(for: side.opponent)
        var steps = 0
        for (i, coord) in path.enumerated() {
            if enemies.contains(coord) { break }
            let inView = map.visibleTiles(from: coord, sight: unit.stats.sight)
            let sawNewEnemy = livingUnits(of: side.opponent).contains {
                !seen.contains($0.id) && inView.contains($0.position)
            }
            if friends.contains(coord) { continue }
            steps = i + 1
            if sawNewEnemy { break }
        }
        guard steps > 0 else { throw RuleError.invalidPath }

        let walked = Array(path.prefix(steps))
        for coord in walked {
            units[index].position = coord
            explore(side)
        }
        spend(Movement.ap(forPoints: costs[steps - 1], kind: unit.kind), unit: index)

        let route = [unit.position] + walked
        let label = UnitLabel(unit)
        record(.unitMoved(unit: label, path: route), for: side)
        let watchedRoute = route.filter(watched.contains)
        if !watchedRoute.isEmpty {
            record(.unitMoved(unit: label, path: watchedRoute), for: side.opponent)
        }
        for enemy in visibleEnemies(of: side) where seen.insert(enemy.id).inserted {
            record(.enemySpotted(unit: UnitLabel(enemy)), for: side)
        }

        if case .extraction(var payload) = objective, payload.carrierID == unit.id {
            payload.position = units[index].position
            objective = .extraction(payload)
            if map.spawns[side.rawValue].contains(payload.position) {
                end(winner: side, reason: .objective)
            }
        }
    }

    private mutating func attack(_ index: Int, targetID: Int) throws {
        let unit = units[index]
        guard apAvailable(to: unit) >= unit.stats.attackAP else { throw RuleError.notEnoughAP }
        guard let option = attackOptions(for: unit, enemies: visibleEnemies(of: unit.side))
            .first(where: { $0.targetID == targetID }),
              let targetIndex = units.firstIndex(where: { $0.id == targetID })
        else { throw RuleError.invalidTarget }

        spend(unit.stats.attackAP, unit: index)
        let dice = (0..<2).map { _ in Int.random(in: 1...6, using: &random) }
        let outcome = Combat.outcome(
            dice: dice, modifiers: option.modifiers, threshold: option.threshold)
        let damage = switch outcome {
        case .miss: 0
        case .hit: unit.stats.damage
        case .crit: unit.stats.critDamage
        }
        let target = UnitLabel(units[targetIndex])
        var report = AttackReport(
            attacker: UnitLabel(unit), target: target, dice: dice, modifiers: option.modifiers,
            threshold: option.threshold, outcome: outcome, damage: damage)
        record(.attack(report), for: unit.side)
        if !visibleTiles(for: target.side).contains(unit.position) { report.attacker = nil }
        record(.attack(report), for: target.side)

        units[targetIndex].health = max(0, units[targetIndex].health - damage)
        guard !units[targetIndex].isAlive else { return }
        record(.unitDefeated(unit: target))
        if case .extraction(var payload) = objective, payload.carrierID == targetID {
            payload.carrierID = nil
            objective = .extraction(payload)
            record(.payloadDropped)
        }
        if livingUnits(of: target.side).isEmpty { end(winner: unit.side, reason: .elimination) }
    }

    private mutating func interact(_ index: Int) throws {
        let unit = units[index]
        guard apAvailable(to: unit) >= Rules.interactAP else { throw RuleError.notEnoughAP }
        guard canInteract(unit) else { throw RuleError.nothingToInteract }
        spend(Rules.interactAP, unit: index)

        switch objective {
        case .elimination, .kingOfTheHill:
            break
        case .extraction(var payload):
            payload.carrierID = unit.id
            payload.position = unit.position
            objective = .extraction(payload)
            record(.payloadTaken(side: unit.side))
            if map.spawns[unit.side.rawValue].contains(unit.position) {
                end(winner: unit.side, reason: .objective)
            }
        case .sabotage(var sabotage):
            let owner = unit.side.opponent
            sabotage.damage[owner.rawValue] += 1
            objective = .sabotage(sabotage)
            record(.deviceDamaged(owner: owner, damage: sabotage.damage[owner.rawValue]))
            if sabotage.damage[owner.rawValue] >= Rules.sabotageGoal {
                end(winner: unit.side, reason: .objective)
            }
        }
    }

    private mutating func endTurn() {
        if case .kingOfTheHill(var hill) = objective {
            let inZone = Set(units.filter { $0.isAlive && hill.zone.contains($0.position) }.map(\.side))
            if inZone == [activeSide] {
                hill.held[activeSide.rawValue] += 1
                objective = .kingOfTheHill(hill)
                record(.hillHeld(side: activeSide, turns: hill.held[activeSide.rawValue]))
                if hill.held[activeSide.rawValue] >= Rules.hillGoal {
                    return end(winner: activeSide, reason: .objective)
                }
            }
        }
        players[activeSide.rawValue].ap = 0
        activeSide = activeSide.opponent
        turn += 1
        players[activeSide.rawValue].ap = Rules.apPerTurn
        for i in units.indices { units[i].apSpent = 0 }
        record(.turnStarted(side: activeSide))
    }

    private mutating func end(winner: Side, reason: MatchResult.Reason) {
        let result = MatchResult(winner: winner, reason: reason)
        self.result = result
        record(.matchEnded(result))
    }

    // MARK: - Knowledge

    private mutating func explore(_ side: Side) {
        players[side.rawValue].explored.formUnion(visibleTiles(for: side).map(map.index))
    }

    /// Adds an event to the log of one side, or of both.
    private mutating func record(_ event: GameEvent, for side: Side? = nil) {
        for s in side.map({ [$0] }) ?? Side.allCases {
            players[s.rawValue].log.append(LogEntry(turn: turn, event: event))
        }
    }
}
