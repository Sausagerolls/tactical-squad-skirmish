public struct Coord: Hashable, Codable, Sendable {
    public var x: Int
    public var y: Int

    public init(_ x: Int, _ y: Int) {
        self.x = x
        self.y = y
    }

    /// Steps to another tile when a diagonal step counts as one.
    public func distance(to other: Coord) -> Int {
        max(abs(x - other.x), abs(y - other.y))
    }

    /// The eight tiles around this one, including any outside the map.
    public var neighbours: [Coord] {
        [(0, -1), (1, 0), (0, 1), (-1, 0), (1, -1), (1, 1), (-1, 1), (-1, -1)]
            .map { Coord(x + $0.0, y + $0.1) }
    }
}

/// Anything that can say what stands on a tile. Returns nil outside the map
/// and for tiles that the source does not know.
public protocol TileSource {
    func tile(at coord: Coord) -> Tile?
}

public struct Tile: Hashable, Codable, Sendable {
    public enum Terrain: String, Codable, Sendable {
        case grass, floor, rock, bush, water, wall, crate, tree, device
    }

    public enum Cover: Int, Codable, Sendable, Comparable {
        case none, low, full

        public static func < (a: Cover, b: Cover) -> Bool { a.rawValue < b.rawValue }
    }

    public var terrain: Terrain
    /// Ground height in levels.
    public var elevation: Int
    /// Height of whatever stands on the ground, in half levels. It blocks sight.
    public var obstacleHeight: Int
    /// Cover that this tile gives to units standing next to it.
    public var cover: Cover
    public var isPassable: Bool
    /// Movement points needed to enter.
    public var moveCost: Int

    public init(
        _ terrain: Terrain, elevation: Int = 0, obstacleHeight: Int = 0,
        cover: Cover = .none, isPassable: Bool = true, moveCost: Int = 1
    ) {
        self.terrain = terrain
        self.elevation = elevation
        self.obstacleHeight = obstacleHeight
        self.cover = cover
        self.isPassable = isPassable
        self.moveCost = moveCost
    }

    public static let grass = Tile(.grass)
    public static let floor = Tile(.floor)
    public static let bush = Tile(.bush, moveCost: 2)
    public static let water = Tile(.water, isPassable: false)
    public static let wall = Tile(.wall, obstacleHeight: 2, cover: .full, isPassable: false)
    public static let lowWall = Tile(.wall, obstacleHeight: 1, cover: .low, isPassable: false)
    public static let crate = Tile(.crate, obstacleHeight: 1, cover: .low, isPassable: false)
    public static let tree = Tile(.tree, obstacleHeight: 3, cover: .full, isPassable: false)
    public static let device = Tile(.device, obstacleHeight: 1, cover: .low, isPassable: false)

    public static func platform(_ elevation: Int) -> Tile { Tile(.rock, elevation: elevation) }
}

public struct GameMap: Codable, Sendable, Equatable, TileSource {
    public let width: Int
    public let height: Int
    /// Row by row: the tile at (x, y) is `tiles[y * width + x]`.
    public var tiles: [Tile]
    /// Start tiles by `Side.rawValue`.
    public var spawns: [[Coord]]

    public init(width: Int, height: Int, tiles: [Tile], spawns: [[Coord]]) {
        precondition(tiles.count == width * height && spawns.count == 2)
        self.width = width
        self.height = height
        self.tiles = tiles
        self.spawns = spawns
    }

    public func contains(_ coord: Coord) -> Bool {
        coord.x >= 0 && coord.y >= 0 && coord.x < width && coord.y < height
    }

    public func index(_ coord: Coord) -> Int { coord.y * width + coord.x }

    public func tile(at coord: Coord) -> Tile? {
        contains(coord) ? tiles[index(coord)] : nil
    }

    public var coords: [Coord] {
        (0..<height).flatMap { y in (0..<width).map { Coord($0, y) } }
    }
}
