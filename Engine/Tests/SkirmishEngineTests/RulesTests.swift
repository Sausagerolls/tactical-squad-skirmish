import Foundation
import Testing
@testable import SkirmishEngine

struct MovementTests {
    @Test func spendsSharedPoolUpToTheUnitLimit() throws {
        var game = try Board("ab..........", "############", "...........x").match([.scout, .scout], [.scout])
        #expect(game.view(for: .first).ap == Rules.openingAP)
        try game.apply(.move(unitID: 1, path: (2...7).map { Coord($0, 0) }), by: .first)
        #expect(game.view(for: .first).ap == Rules.openingAP - 2)
        #expect(throws: RuleError.notEnoughAP) {
            try game.apply(.move(unitID: 1, path: [6, 5, 4, 3, 2, 3, 4].map { Coord($0, 0) }), by: .first)
        }
        try game.apply(.move(unitID: 1, path: (2...6).reversed().map { Coord($0, 0) }), by: .first)
        #expect(game.view(for: .first).ap == Rules.openingAP - 4)
        #expect(throws: RuleError.notEnoughAP) {
            try game.apply(.move(unitID: 1, path: [Coord(3, 0)]), by: .first)
        }
        #expect(game.view(for: .first).moves(for: game.units[1]).isEmpty)
    }

    @Test func rejectsIllegalPaths() throws {
        let game = try Board("ab#..", "..#..", "...2x").match([.scout, .scout], [.scout])
        for path in [
            [], [Coord(1, 0)], [Coord(0, 2)], [Coord(-1, 0)],
            [Coord(0, 1), Coord(1, 1), Coord(2, 1)], // wall
            [Coord(0, 1), Coord(1, 2), Coord(2, 2), Coord(3, 2)], // two levels up
        ] {
            var copy = game
            #expect(throws: RuleError.invalidPath) {
                try copy.apply(.move(unitID: one, path: path), by: .first)
            }
            #expect(copy == game, "a rejected action must change nothing")
        }
    }

    @Test func stepCosts() {
        let map = Board(".1.", "#..").map
        #expect(Movement.stepCost(from: Coord(0, 0), to: Coord(1, 0), in: map) == 2)
        #expect(Movement.stepCost(from: Coord(1, 0), to: Coord(2, 0), in: map) == 1)
        #expect(Movement.stepCost(from: Coord(0, 0), to: Coord(1, 1), in: map) == nil, "cuts a corner")
        #expect(Movement.stepCost(from: Coord(2, 0), to: Coord(1, 1), in: map) == 1)
    }

    @Test func stopsWhenAnEnemyAppears() throws {
        let board = Board("a.....", "####..", "x.....")
        var game = try board.match([.scout], [.scout])
        #expect(game.view(for: .first).enemies.isEmpty)
        // Exploring first makes the far tiles known.
        game.players[0].explored = Set(game.map.tiles.indices)
        let plan = [Coord(1, 0), Coord(2, 0), Coord(3, 0), Coord(4, 0), Coord(5, 1), Coord(5, 2), Coord(4, 2)]
        try game.apply(.move(unitID: one, path: plan), by: .first)
        let view = game.view(for: .first)
        #expect(view.enemies.map(\.id) == [two])
        #expect(view.ownUnits[0].position == Coord(5, 2), "stops one tile early")
        #expect(view.log.contains { if case .enemySpotted = $0.event { true } else { false } })
    }

    @Test func offeredMovesAreAccepted() throws {
        for seed in UInt64(1)...5 {
            let game = try GameState(
                players: [.init(name: "A", squad: [.scout, .heavy]), .init(name: "B", squad: [.sniper])],
                objective: .elimination, seed: seed)
            let view = game.view(for: .first)
            for unit in view.ownUnits {
                let moves = view.moves(for: unit)
                #expect(!moves.isEmpty)
                for move in moves.values {
                    var copy = game
                    try copy.apply(.move(unitID: unit.id, path: move.path), by: .first)
                    #expect(copy.players[0].ap == game.players[0].ap - move.ap
                        || !copy.view(for: .first).enemies.isEmpty)
                }
            }
        }
    }
}

struct CombatTests {
    @Test func hitMissAndCrit() throws {
        for (sum, health, outcome) in [
            (6, 4, AttackReport.Outcome.miss), (7, 2, .hit), (12, 1, .crit),
        ] {
            var game = try Board("a..x").match([.rifleman], [.rifleman], seed: seed(rolling: sum))
            try game.apply(.attack(unitID: one, targetID: two), by: .first)
            #expect(game.units[1].health == health)
            guard case .attack(let report)? = game.view(for: .second).log.last?.event else {
                Issue.record("no attack in the log")
                return
            }
            #expect(report.outcome == outcome)
            #expect(report.total == sum)
        }
    }

    @Test func coverFacesTheAttacker() {
        let board = Board("..a..", ".....", "..-..", "b.x#c")
        func cover(_ letter: Character) -> Tile.Cover {
            Combat.cover(of: board.at("x"), from: board.at(letter), in: board.map)
        }
        #expect(cover("a") == .low)
        #expect(cover("b") == .none)
        #expect(cover("c") == .full)
    }

    @Test func highGroundHelps() {
        let map = Board("1.").map
        #expect(Combat.modifiers(from: Coord(0, 0), to: Coord(1, 0), in: map).map(\.value) == [1])
        #expect(Combat.modifiers(from: Coord(1, 0), to: Coord(0, 0), in: map).map(\.value) == [-1])
    }

    @Test func odds() {
        func hits(_ threshold: Int, _ value: Int = 0) -> Int {
            AttackOption(attackerID: 0, targetID: 1,
                         modifiers: [.init(reason: .fullCover, value: value)], threshold: threshold).hitsIn36
        }
        #expect(hits(7) == 21)
        #expect(hits(7, -2) == 10)
        #expect(hits(2, 5) == 35, "two ones always miss")
        #expect(hits(12, -9) == 1, "two sixes always hit")
    }

    @Test func needsRangeAndOwnLine() throws {
        var far = try Board("a....x").match([.breacher], [.scout])
        #expect(far.view(for: .first).attackOptions.isEmpty)
        #expect(throws: RuleError.invalidTarget) {
            try far.apply(.attack(unitID: one, targetID: two), by: .first)
        }
        // "b" sees the enemy, "a" does not.
        let walled = try Board("a#x", ".#.", "..b").match([.rifleman, .rifleman], [.scout])
        #expect(walled.view(for: .first).attackOptions.map(\.attackerID) == [1])
    }

    @Test func sniperNeedsASpotterAndStaysHidden() throws {
        let alone = try Board("a..........x").match([.sniper], [.heavy])
        #expect(alone.view(for: .first).attackOptions.isEmpty)
        var spotted = try Board("a..........x", ".....b......", "............")
            .match([.sniper, .scout], [.heavy])
        try spotted.apply(.attack(unitID: one, targetID: two), by: .first)
        guard case .attack(let report)? = spotted.view(for: .second).log.last?.event else {
            Issue.record("no attack in the log")
            return
        }
        #expect(report.attacker == nil)
    }
}

struct ObjectiveTests {
    @Test func eliminationEndsTheMatch() throws {
        var game = try Board("a.x").match([.heavy], [.scout], seed: seed(rolling: 9))
        try game.apply(.attack(unitID: one, targetID: two), by: .first)
        #expect(game.result == MatchResult(winner: .first, reason: .elimination))
        #expect(throws: RuleError.matchOver) { try game.apply(.endTurn, by: .first) }
    }

    @Test func hillNeedsThreeUncontestedTurns() throws {
        let board = Board("a....", ".....", "....x")
        let alone = Objective.kingOfTheHill(.init(zone: [Coord(0, 0), Coord(1, 0)]))
        var game = try board.match([.scout], [.scout], objective: alone)
        for turn in 1...3 {
            #expect(game.result == nil)
            try game.apply(.endTurn, by: .first)
            if turn < 3 { try game.apply(.endTurn, by: .second) }
        }
        #expect(game.result == MatchResult(winner: .first, reason: .objective))

        let shared = Objective.kingOfTheHill(.init(zone: [Coord(0, 0), Coord(4, 2)]))
        var contested = try board.match([.scout], [.scout], objective: shared)
        try contested.apply(.endTurn, by: .first)
        #expect(contested.objective == shared)
    }

    @Test func payloadIsCarriedDroppedAndExtracted() throws {
        let board = Board("a.....x")
        let payload = Objective.extraction(.init(position: Coord(1, 0)))
        var game = try board.match([.scout], [.scout], objective: payload)
        try game.apply(.move(unitID: one, path: [Coord(1, 0)]), by: .first)
        #expect(game.view(for: .first).interactors == [one])
        try game.apply(.interact(unitID: one), by: .first)
        var won = game
        try won.apply(.move(unitID: one, path: [Coord(0, 0)]), by: .first)
        #expect(won.result == MatchResult(winner: .first, reason: .objective))

        game.units[0].health = 1
        try game.apply(.endTurn, by: .first)
        game.random = SeededRandom(seed: seed(rolling: 9))
        try game.apply(.attack(unitID: two, targetID: one), by: .second)
        #expect(game.objective == payload)
        #expect(game.view(for: .second).log.contains { $0.event == .payloadDropped })
    }

    @Test func sabotageNeedsThreeCharges() throws {
        let devices = Objective.sabotage(.init(devices: [Coord(0, 2), Coord(1, 0)]))
        var game = try Board("a......x", "........", "........").match([.scout], [.scout], objective: devices)
        try game.apply(.interact(unitID: one), by: .first)
        try game.apply(.interact(unitID: one), by: .first)
        #expect(throws: RuleError.notEnoughAP) { try game.apply(.interact(unitID: one), by: .first) }
        try game.apply(.endTurn, by: .first)
        #expect(throws: RuleError.nothingToInteract) { try game.apply(.interact(unitID: two), by: .second) }
        try game.apply(.endTurn, by: .second)
        try game.apply(.interact(unitID: one), by: .first)
        #expect(game.result == MatchResult(winner: .first, reason: .objective))
    }

    @Test func turnOwnershipAndSurrender() throws {
        var game = try Board("a.x").match([.scout], [.scout])
        #expect(throws: RuleError.notYourTurn) { try game.apply(.endTurn, by: .second) }
        #expect(throws: RuleError.noSuchUnit) {
            try game.apply(.move(unitID: two, path: [Coord(1, 0)]), by: .first)
        }
        try game.apply(.surrender, by: .second)
        #expect(game.result == MatchResult(winner: .first, reason: .surrender))
    }

    @Test func squadLimits() {
        #expect(Rules.isValidSquad([.rifleman, .rifleman, .rifleman, .rifleman]))
        #expect(!Rules.isValidSquad([.heavy, .heavy, .heavy]))
        #expect(!Rules.isValidSquad([]))
    }
}

struct FogTests {
    @Test func hiddenUnitsNeverReachTheOtherPlayer() throws {
        var game = try Board("a......", "#######", "x......").match([.scout], [.scout])
        try game.apply(.move(unitID: one, path: [Coord(1, 0), Coord(2, 0)]), by: .first)
        let view = game.view(for: .second)
        #expect(view.enemies.isEmpty)
        #expect(view.tile(at: Coord(0, 0)) == nil)
        let json = String(decoding: try JSONEncoder().encode(view), as: UTF8.self)
        #expect(!json.contains("Ash"), "the name of the hidden unit")
        #expect(!json.contains("unitMoved"))
        #expect(!json.contains("random"))
    }

    @Test func opponentSeesOnlyPartOfAMove() throws {
        var game = try Board("a......", "###.###", "...x...").match([.scout], [.scout])
        game.players[0].explored = Set(game.map.tiles.indices)
        let watched = game.visibleTiles(for: .second)
        try game.apply(.move(unitID: one, path: (1...6).map { Coord($0, 0) }), by: .first)
        let paths = game.view(for: .second).log.compactMap {
            if case .unitMoved(_, let path) = $0.event { path } else { nil }
        }
        #expect(paths.count == 1)
        #expect(paths.joined().allSatisfy(watched.contains))
        #expect(!paths.joined().contains(Coord(0, 0)))
    }

    @Test func exploredGroundIsRemembered() throws {
        var game = try Board("a..........", "...........", "##########x").match([.scout], [.scout])
        game.players[0].explored.insert(10)
        let view = game.view(for: .first)
        #expect(view.tile(at: Coord(10, 0)) != nil)
        #expect(!view.visible.contains(Coord(10, 0)))
    }
}

struct MapTests {
    @Test(arguments: ObjectiveKind.allCases)
    func generatedMapsAreFairAndConnected(kind: ObjectiveKind) {
        var layouts: Set<[Tile]> = []
        for seed in UInt64(0)..<60 {
            var random = SeededRandom(seed: seed)
            let (map, objective) = MapGenerator.generate(objective: kind, using: &random)
            #expect(MapGenerator.isPlayable(map, objective))
            #expect(map.coords.allSatisfy { map.tile(at: $0) == map.tile(at: MapGenerator.rotated($0)) })
            #expect(map.tiles.contains { $0.cover == .full }, "seed \(seed) fell back to open ground")
            layouts.insert(map.tiles)
        }
        #expect(layouts.count == 60)
    }

    @Test func prefabsAreValid() {
        for prefab in Prefab.all {
            #expect(prefab.rows.allSatisfy { $0.count == prefab.width })
            #expect(prefab.rows.joined().allSatisfy { $0 == " " || Prefab.legend[$0] != nil })
            #expect(prefab.turned.turned.turned.turned.rows == prefab.rows)
        }
    }
}

