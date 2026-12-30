@testable import SkirmishEngine

/// Picks a reasonable action from what one player can see.
enum Bot {
    static func choose(_ view: PlayerView, _ random: inout SeededRandom) -> PlayerAction {
        if let id = view.interactors.min() { return .interact(unitID: id) }
        if let shot = view.attackOptions.max(by: { $0.hitsIn36 < $1.hitsIn36 }) {
            return .attack(unitID: shot.attackerID, targetID: shot.targetID)
        }
        let goal = goal(for: view)
        for unit in view.ownUnits where unit.isAlive {
            let distance = unit.position.distance(to: goal)
            let moves = view.moves(for: unit).sorted {
                ($0.key.distance(to: goal), $0.value.ap, $0.key.y, $0.key.x)
                    < ($1.key.distance(to: goal), $1.value.ap, $1.key.y, $1.key.x)
            }
            // A random detour now and then gets the bot out of dead ends.
            if distance > 1, Int.random(in: 0..<5, using: &random) == 0,
               let any = moves.randomElement(using: &random) {
                return .move(unitID: unit.id, path: any.value.path)
            }
            if let best = moves.first, best.key.distance(to: goal) < distance {
                return .move(unitID: unit.id, path: best.value.path)
            }
        }
        return .endTurn
    }

    private static func goal(for view: PlayerView) -> Coord {
        switch view.objective {
        case .elimination:
            // Hunts what it sees, and otherwise patrols the map.
            let patrol = [view.spawns[0][0], Coord(view.width / 2, view.height / 2), view.spawns[1][0]]
            return view.enemies.first?.position ?? patrol[(view.turn / 8 + view.side.rawValue) % 3]
        case .kingOfTheHill(let hill):
            return hill.zone[0]
        case .extraction(let payload):
            let mine = view.ownUnits.contains { $0.id == payload.carrierID }
            return mine ? view.spawns[view.side.rawValue][0] : payload.position
        case .sabotage(let sabotage):
            return sabotage.devices[view.side.opponent.rawValue]
        }
    }
}
