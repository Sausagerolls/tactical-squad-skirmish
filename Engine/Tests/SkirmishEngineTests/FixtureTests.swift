import Foundation
import Testing
@testable import SkirmishEngine

/// `Fixtures/matches.json` holds matches in progress and what the engine makes of
/// them. The Kotlin engine reads the same file, which keeps the two in step.
///
/// After an intended rule change, write a new file with
/// `UPDATE_FIXTURES=1 swift test --filter FixtureTests`.
struct FixtureTests {
    struct Fixture: Codable, Equatable {
        struct Move: Codable, Hashable {
            let unitID: Int
            let to: Coord
            let ap: Int
        }

        let state: GameState
        let views: [PlayerView]
        let moves: Set<Move>

        init(_ state: GameState) {
            self.state = state
            views = Side.allCases.map(state.view)
            moves = Set(views[state.activeSide.rawValue].ownUnits.flatMap { unit in
                state.view(for: state.activeSide).moves(for: unit).map {
                    Move(unitID: unit.id, to: $0.key, ap: $0.value.ap)
                }
            })
        }
    }

    static let file = URL(filePath: #filePath).appending(path: "../../../../Fixtures/matches.json").standardized

    @Test func engineMatchesTheFixtures() throws {
        if ProcessInfo.processInfo.environment["UPDATE_FIXTURES"] != nil {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            try encoder.encode(ObjectiveKind.allCases.map(record)).write(to: Self.file)
        }
        let fixtures = try JSONDecoder().decode([Fixture].self, from: Data(contentsOf: Self.file))
        #expect(fixtures.count == ObjectiveKind.allCases.count)
        for fixture in fixtures {
            #expect(Fixture(fixture.state) == fixture)
            #expect(fixture.views.contains { !$0.enemies.isEmpty && !$0.attackOptions.isEmpty })
        }
    }

    /// Plays until both sides have fought and the active side has a target.
    private func record(_ kind: ObjectiveKind) throws -> Fixture {
        for seed in UInt64(1)... {
            var game = try GameState(
                players: [
                    .init(name: "Robin", squad: [.scout, .rifleman, .breacher, .rifleman]),
                    .init(name: "Sam", squad: [.scout, .sniper, .heavy]),
                ],
                objective: kind, seed: seed)
            var random = SeededRandom(seed: seed)
            while game.result == nil {
                let view = game.view(for: game.activeSide)
                let fights = view.log.count { if case .attack = $0.event { true } else { false } }
                if fights >= 3, view.attackOptions.count >= 2 {
                    game.random = SeededRandom(seed: 1)
                    return Fixture(game)
                }
                try game.apply(Bot.choose(view, &random), by: view.side)
            }
        }
        fatalError("unreachable")
    }
}
