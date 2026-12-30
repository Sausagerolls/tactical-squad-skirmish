/// Hand-made map pieces, drawn as text. A space keeps the ground that is already there.
struct Prefab {
    let rows: [[Character]]

    init(_ rows: String...) { self.rows = rows.map(Array.init) }
    private init(rows: [[Character]]) { self.rows = rows }

    static let legend: [Character: Tile] = [
        "#": .wall, "-": .lowWall, ".": .floor, "c": .crate, "T": .tree,
        "~": .water, "b": .bush, "1": .platform(1), "2": .platform(2),
    ]

    static let all = [
        Prefab("##.##",
               "#...#",
               "..c..",
               "#...#",
               "##.##"),
        Prefab("###.#",
               "#...#",
               "#.c..",
               "#...#",
               "#.###"),
        Prefab("##.#",
               "#..-",
               "....",
               "#.--"),
        Prefab("--.--",
               "-...-",
               "..#..",
               "-...-"),
        Prefab("1111",
               "1221",
               "1221",
               "1111"),
        Prefab(" 11 ",
               "1111",
               "1111",
               " 11 "),
        Prefab(" ~~ ",
               "~~~~",
               "~~~ "),
        Prefab("T b",
               " T ",
               "b T"),
        Prefab("cc ",
               "  c",
               "c  "),
    ]

    var width: Int { rows[0].count }
    var height: Int { rows.count }

    var turned: Prefab {
        Prefab(rows: (0..<width).map { x in rows.reversed().map { $0[x] } })
    }
}

public enum MapGenerator {
    // Odd sizes give the map a single centre tile, equally far from both sides.
    public static let width = 17
    public static let height = 23
    static let centre = Coord(width / 2, height / 2)

    /// Generates the lower half and turns it by 180 degrees to make the upper
    /// half, so both sides get the same ground.
    public static func generate(
        objective kind: ObjectiveKind, using random: inout SeededRandom
    ) -> (map: GameMap, objective: Objective) {
        for _ in 0..<100 {
            let result = attempt(objective: kind, prefabs: 6, using: &random)
            let walls = result.map.tiles.count { $0.cover == .full }
            if walls >= 16, isPlayable(result.map, result.objective) { return result }
        }
        // Open ground always works.
        return attempt(objective: kind, prefabs: 0, using: &random)
    }

    static func rotated(_ coord: Coord) -> Coord {
        Coord(width - 1 - coord.x, height - 1 - coord.y)
    }

    private static func attempt(
        objective kind: ObjectiveKind, prefabs: Int, using random: inout SeededRandom
    ) -> (map: GameMap, objective: Objective) {
        let spawn = [height - 1, height - 2].flatMap { y in
            // From the middle outwards, so that small squads start together.
            [8, 7, 9, 6, 10, 5, 11].map { Coord($0, y) }
        }
        let zone = [centre] + centre.neighbours
        let device = Coord(centre.x, height - 5)

        var map = GameMap(
            width: width, height: height,
            tiles: Array(repeating: .grass, count: width * height),
            spawns: [spawn, spawn.map(rotated)]
        )
        var taken = Set(spawn + zone + [device] + device.neighbours)
        func place(_ tile: Tile, at coord: Coord) {
            map.tiles[map.index(coord)] = tile
            map.tiles[map.index(rotated(coord))] = tile
        }

        var placed = 0
        for _ in 0..<60 where placed < prefabs {
            var prefab = Prefab.all.randomElement(using: &random)!
            for _ in 0..<Int.random(in: 0..<4, using: &random) { prefab = prefab.turned }
            let origin = Coord(
                Int.random(in: 0...(width - prefab.width), using: &random),
                Int.random(in: (centre.y + 1)...(height - prefab.height), using: &random)
            )
            let area = (0..<prefab.height).flatMap { y in
                (0..<prefab.width).map { Coord(origin.x + $0, origin.y + y) }
            }
            guard taken.isDisjoint(with: area) else { continue }
            for coord in area {
                if let tile = Prefab.legend[prefab.rows[coord.y - origin.y][coord.x - origin.x]] {
                    place(tile, at: coord)
                }
                // Keeps a lane around each prefab.
                taken.formUnion([coord] + coord.neighbours)
            }
            placed += 1
        }

        if prefabs > 0 {
            for y in centre.y..<height {
                for x in 0..<width where !taken.contains(Coord(x, y)) {
                    guard Int.random(in: 0..<100, using: &random) < 9 else { continue }
                    let tile = [Tile.tree, .crate, .bush].randomElement(using: &random)!
                    place(tile, at: Coord(x, y))
                }
            }
        }

        switch kind {
        case .elimination:
            return (map, .elimination)
        case .kingOfTheHill:
            return (map, .kingOfTheHill(.init(zone: zone)))
        case .extraction:
            return (map, .extraction(.init(position: centre)))
        case .sabotage:
            place(.device, at: device)
            return (map, .sabotage(.init(devices: [device, rotated(device)])))
        }
    }

    /// Whether a unit can walk from any start tile to the enemy start and the objective.
    static func isPlayable(_ map: GameMap, _ objective: Objective) -> Bool {
        let reached = Movement.paths(from: map.spawns[0][0], points: 500, in: map)
        var goals = map.spawns.flatMap { $0 }
        switch objective {
        case .elimination: break
        case .kingOfTheHill(let hill): goals += hill.zone
        case .extraction(let payload): goals.append(payload.position)
        case .sabotage(let sabotage): goals += sabotage.devices.flatMap(\.neighbours)
        }
        return goals.allSatisfy { reached[$0] != nil }
    }
}
