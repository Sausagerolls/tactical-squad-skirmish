/// Walks every tile that the straight line between two tile centres touches,
/// both ends included, until `visit` returns false. Returns whether it got to the end.
///
/// `visit` receives one tile, or the two tiles beside a corner when the line
/// passes exactly through that corner. `enter / length` and `exit / length` are
/// the fractions of the line where the stretch starts and ends. All are integers,
/// so comparisons are exact in both directions.
@inline(__always)
@discardableResult
func walkLine(
    from start: Coord, to end: Coord,
    visit: (_ tile: Coord, _ other: Coord?, _ enter: Int, _ exit: Int, _ length: Int) -> Bool
) -> Bool {
    let dx = abs(end.x - start.x), dy = abs(end.y - start.y)
    let signX = (end.x - start.x).signum(), signY = (end.y - start.y).signum()

    // The line leaves column i at fraction (2i + 1) / 2dx, and row j at (2j + 1) / 2dy.
    // Multiplying by `length` turns both into integers on the same scale.
    let length = 2 * max(dx, 1) * max(dy, 1)
    var tile = start
    var i = 0, j = 0, enter = 0
    while i < dx || j < dy {
        let column = dx == 0 ? Int.max : (2 * i + 1) * max(dy, 1)
        let row = dy == 0 ? Int.max : (2 * j + 1) * max(dx, 1)
        let exit = min(column, row)
        guard visit(tile, nil, enter, exit, length) else { return false }
        if column == row {
            let sides = (Coord(tile.x + signX, tile.y), Coord(tile.x, tile.y + signY))
            guard visit(sides.0, sides.1, exit, exit, length) else { return false }
        }
        if column <= row { i += 1; tile.x += signX }
        if row <= column { j += 1; tile.y += signY }
        enter = exit
    }
    return visit(tile, nil, enter, length, length)
}

extension GameMap {
    /// Whether units standing on two tiles see each other, ignoring distance.
    ///
    /// The line runs from eye to eye, 0.75 levels above the ground of each unit.
    /// - A tile between them blocks when its ground plus obstacle rises above the line.
    /// - The two end tiles never block, so a wall can itself be seen.
    /// - At an exact corner, both tiles beside it must block. Units look past one
    ///   corner, but not between two walls that touch diagonally.
    /// - The result is symmetric. Units do not block sight.
    public func hasLineOfSight(from: Coord, to: Coord) -> Bool {
        guard contains(from), contains(to) else { return false }
        // Heights are counted in quarter levels, which makes all of them integers.
        let startEye = tiles[index(from)].elevation * 4 + 3
        let climb = tiles[index(to)].elevation * 4 + 3 - startEye

        return walkLine(from: from, to: to) { tile, other, enter, exit, length in
            if other == nil, tile == from || tile == to { return true }
            // The line is straight, so its lowest point over a tile is at one end of the stretch.
            let lineHeight = startEye * length + climb * (climb < 0 ? exit : enter)
            func blocks(_ coord: Coord) -> Bool {
                let tile = tiles[index(coord)]
                return (tile.elevation * 4 + tile.obstacleHeight * 2) * length > lineHeight
            }
            guard blocks(tile) else { return true }
            guard let other else { return false }
            return !blocks(other)
        }
    }

    /// Tiles seen from `coord` within `sight` tiles.
    public func visibleTiles(from coord: Coord, sight: Int) -> Set<Coord> {
        var visible: Set<Coord> = []
        for y in max(0, coord.y - sight)...min(height - 1, coord.y + sight) {
            for x in max(0, coord.x - sight)...min(width - 1, coord.x + sight)
            where hasLineOfSight(from: coord, to: Coord(x, y)) {
                visible.insert(Coord(x, y))
            }
        }
        return visible
    }
}
