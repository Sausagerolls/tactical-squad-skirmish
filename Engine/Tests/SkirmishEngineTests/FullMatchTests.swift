import Foundation
import Testing
@testable import SkirmishEngine

struct FullMatchTests {
    /// Plays a whole match with a simple bot that uses only its `PlayerView`.
    @Test(arguments: ObjectiveKind.allCases, UInt64(1)...6)
    func botsFinishMatches(kind: ObjectiveKind, seed: UInt64) throws {
        var game = try GameState(
            players: [
                .init(name: "A", squad: [.scout, .rifleman, .breacher, .rifleman]),
                .init(name: "B", squad: [.scout, .sniper, .heavy]),
            ],
            objective: kind, seed: seed)
        var random = SeededRandom(seed: seed)
        var actions = 0
        while game.result == nil, actions < 3000 {
            let view = game.view(for: game.activeSide)
            try game.apply(Bot.choose(view, &random), by: view.side)
            actions += 1
            let positions = game.units.filter(\.isAlive).map(\.position)
            guard (0...Rules.apPerTurn).contains(game.players[view.side.rawValue].ap),
                  Set(positions).count == positions.count
            else {
                Issue.record("broken state after \(actions) actions")
                return
            }
        }
        #expect(game.result != nil)

        let copy = try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(game))
        #expect(copy == game, "a saved match must load unchanged")
    }
}
