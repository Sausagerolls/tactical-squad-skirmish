import CoreGraphics
import SkirmishEngine

/// Maps tiles to points. Raised ground is drawn shifted up, with its front face
/// showing. The board is turned so that the player's own start is at the bottom.
struct BoardLayout {
    let view: PlayerView
    let tileSize: CGFloat

    /// How far one level of height shifts a tile up.
    var lift: CGFloat { tileSize * 0.32 }
    /// Room above the back row for tall things.
    private var top: CGFloat { lift * 3 }

    var size: CGSize {
        CGSize(width: CGFloat(view.width) * tileSize, height: CGFloat(view.height) * tileSize + top)
    }

    static func tileSize(fitting size: CGSize, view: PlayerView) -> CGFloat {
        max(1, min(size.width / CGFloat(view.width), size.height / (CGFloat(view.height) + 0.96)))
    }

    /// The tile drawn at a column and row, counted from the top left.
    func coord(column: Int, row: Int) -> Coord {
        view.side == .first
            ? Coord(column, row) : Coord(view.width - 1 - column, view.height - 1 - row)
    }

    private func cell(_ coord: Coord) -> (column: Int, row: Int) {
        let turned = self.coord(column: coord.x, row: coord.y)
        return (turned.x, turned.y)
    }

    /// The square of a tile at a height above the lowest ground.
    func square(_ coord: Coord, levels: CGFloat) -> CGRect {
        let (column, row) = cell(coord)
        return CGRect(
            x: CGFloat(column) * tileSize, y: top + CGFloat(row) * tileSize - levels * lift,
            width: tileSize, height: tileSize)
    }

    /// The square that a unit on this tile stands on.
    func ground(_ coord: Coord) -> CGRect {
        square(coord, levels: CGFloat(view.tile(at: coord)?.elevation ?? 0))
    }

    /// The tile at a point. Checks the front rows first, because they are drawn on top.
    func coord(at point: CGPoint) -> Coord? {
        for row in (0..<view.height).reversed() {
            for column in 0..<view.width {
                let coord = coord(column: column, row: row)
                if ground(coord).contains(point) { return coord }
            }
        }
        return nil
    }
}
