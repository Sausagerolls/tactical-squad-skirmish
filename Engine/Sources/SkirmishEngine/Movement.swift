public struct MoveOption: Sendable, Equatable {
    /// Each tile entered, in order, without the start tile.
    public let path: [Coord]
    public let ap: Int
}

enum Movement {
    /// Movement points for one step, or nil when the step is not possible.
    /// A step climbs or drops at most one level, and climbing costs one point more.
    /// A diagonal step needs both tiles beside it to be free to walk on.
    static func stepCost(from: Coord, to: Coord, in tiles: some TileSource) -> Int? {
        guard from.distance(to: to) == 1,
              let start = tiles.tile(at: from), let end = tiles.tile(at: to),
              end.isPassable, abs(end.elevation - start.elevation) <= 1
        else { return nil }
        if from.x != to.x && from.y != to.y {
            for side in [Coord(from.x, to.y), Coord(to.x, from.y)] {
                guard let tile = tiles.tile(at: side), tile.isPassable,
                      abs(tile.elevation - start.elevation) <= 1
                else { return nil }
            }
        }
        return end.moveCost + (end.elevation > start.elevation ? 1 : 0)
    }

    static func ap(forPoints points: Int, kind: UnitKind) -> Int {
        (points + kind.stats.movePerAP - 1) / kind.stats.movePerAP
    }

    /// The cheapest path to every tile within `points`. Tiles in `blocked` cannot be entered.
    static func paths(
        from start: Coord, points budget: Int, in tiles: some TileSource, blocked: Set<Coord> = []
    ) -> [Coord: (points: Int, path: [Coord])] {
        var best: [Coord: (points: Int, path: [Coord])] = [start: (0, [])]
        // Tiles by exact cost. Costs are small integers, so this replaces a priority queue.
        var frontier: [Int: [Coord]] = [0: [start]]
        var cost = 0
        while cost <= budget, !frontier.isEmpty {
            for coord in frontier.removeValue(forKey: cost) ?? [] {
                guard let current = best[coord], current.points == cost else { continue }
                for next in coord.neighbours where !blocked.contains(next) {
                    guard let step = stepCost(from: coord, to: next, in: tiles) else { continue }
                    let total = cost + step
                    if total <= budget, total < best[next]?.points ?? .max {
                        best[next] = (total, current.path + [next])
                        frontier[total, default: []].append(next)
                    }
                }
            }
            cost += 1
        }
        return best
    }
}
