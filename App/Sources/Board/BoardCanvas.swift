import SkirmishEngine
import SwiftUI

/// Draws the board from back to front, so that tall tiles cover what is behind them.
struct BoardCanvas: View {
    let layout: BoardLayout
    var selectedUnitID: Int?
    var targetID: Int?
    var moves: [Coord: MoveOption] = [:]
    var plannedTile: Coord?

    private var view: PlayerView { layout.view }
    private var size: CGFloat { layout.tileSize }

    var body: some View {
        let path = plannedTile.flatMap { moves[$0]?.path } ?? []
        Canvas { context, _ in
            for row in 0..<view.height {
                for column in 0..<view.width {
                    drawTile(layout.coord(column: column, row: row), in: &context)
                }
                for column in 0..<view.width {
                    let coord = layout.coord(column: column, row: row)
                    drawMarkers(coord, isOnPath: path.contains(coord), in: &context)
                    if let unit = unit(at: coord) { draw(unit, in: &context) }
                }
            }
            if let last = path.last, let move = moves[last] { drawCost(move.ap, at: last, in: &context) }
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Board")
    }

    private func unit(at coord: Coord) -> BattleUnit? {
        view.ownUnits.first { $0.isAlive && $0.position == coord }
            ?? view.enemies.first { $0.position == coord }
    }

    // MARK: - Ground

    private func drawTile(_ coord: Coord, in context: inout GraphicsContext) {
        guard let tile = view.tile(at: coord) else {
            context.fill(Path(layout.square(coord, levels: 0)), with: .color(.black))
            return
        }
        let dim = view.visible.contains(coord) ? 0 : 0.55
        let ground = layout.ground(coord)
        let color = groundColor(tile, coord)
        if tile.elevation > 0 {
            box(top: ground, drop: CGFloat(tile.elevation) * layout.lift, color: color, in: &context)
        } else {
            context.fill(Path(ground), with: .color(color))
        }
        context.stroke(Path(ground), with: .color(.black.opacity(0.18)), lineWidth: 0.5)
        drawFeature(tile, on: ground, in: &context)

        if dim > 0 {
            var area = Path(ground)
            let rise = max(CGFloat(tile.obstacleHeight) / 2, 0) * layout.lift
            area.addRect(CGRect(
                x: ground.minX, y: ground.maxY, width: size, height: CGFloat(tile.elevation) * layout.lift))
            if tile.terrain == .wall || tile.terrain == .tree {
                area.addRect(CGRect(x: ground.minX, y: ground.minY - rise, width: size, height: rise))
            }
            context.fill(area, with: .color(.black.opacity(dim)))
        }
    }

    private func groundColor(_ tile: Tile, _ coord: Coord) -> Color {
        let shade = (coord.x + coord.y).isMultiple(of: 2) ? 0.0 : 0.02
        switch tile.terrain {
        case .floor, .wall: return Color(red: 0.55 - shade, green: 0.51 - shade, blue: 0.45 - shade)
        case .rock:
            let height = Double(tile.elevation) * 0.07
            return Color(red: 0.44 + height - shade, green: 0.46 + height - shade, blue: 0.40 + height - shade)
        case .water: return Color(red: 0.20, green: 0.42 - shade, blue: 0.60 - shade)
        case .grass, .bush, .crate, .tree, .device:
            return Color(red: 0.33 - shade, green: 0.47 - shade, blue: 0.29 - shade)
        }
    }

    private func drawFeature(_ tile: Tile, on ground: CGRect, in context: inout GraphicsContext) {
        let rise = CGFloat(tile.obstacleHeight) / 2 * layout.lift
        switch tile.terrain {
        case .grass, .floor, .rock:
            break
        case .water:
            for y in [0.35, 0.65] {
                var wave = Path()
                wave.move(to: CGPoint(x: ground.minX + size * 0.2, y: ground.minY + size * y))
                wave.addLine(to: CGPoint(x: ground.minX + size * (y + 0.15), y: ground.minY + size * y))
                context.stroke(wave, with: .color(.white.opacity(0.25)), lineWidth: 1)
            }
        case .bush:
            for (x, y, r) in [(0.3, 0.6, 0.2), (0.62, 0.65, 0.22), (0.48, 0.38, 0.2)] {
                let circle = CGRect(
                    x: ground.minX + size * (x - r), y: ground.minY + size * (y - r),
                    width: size * r * 2, height: size * r * 2)
                context.fill(Path(ellipseIn: circle), with: .color(Color(red: 0.24, green: 0.40, blue: 0.20)))
            }
        case .wall:
            let color = tile.cover == .full
                ? Color(red: 0.72, green: 0.70, blue: 0.68) : Color(red: 0.68, green: 0.60, blue: 0.45)
            box(top: ground.offsetBy(dx: 0, dy: -rise), drop: rise, color: color, in: &context)
        case .crate:
            let base = ground.insetBy(dx: size * 0.12, dy: size * 0.12)
            let top = base.offsetBy(dx: 0, dy: -rise)
            box(top: top, drop: rise, color: Color(red: 0.66, green: 0.47, blue: 0.27), in: &context)
            context.stroke(Path(top.insetBy(dx: size * 0.1, dy: size * 0.1)),
                           with: .color(.black.opacity(0.3)), lineWidth: 1)
        case .tree:
            let trunk = CGRect(x: ground.midX - size * 0.07, y: ground.midY - rise * 0.5,
                               width: size * 0.14, height: size * 0.3 + rise * 0.5)
            context.fill(Path(trunk), with: .color(Color(red: 0.36, green: 0.25, blue: 0.16)))
            for (scale, green) in [(0.9, 0.34), (0.6, 0.43), (0.3, 0.50)] {
                let crown = CGRect(x: ground.midX - size * scale / 2, y: ground.midY - rise - size * scale / 2,
                                   width: size * scale, height: size * scale)
                context.fill(Path(ellipseIn: crown), with: .color(Color(red: 0.16, green: green, blue: 0.19)))
            }
        case .device:
            let top = ground.insetBy(dx: size * 0.1, dy: size * 0.1).offsetBy(dx: 0, dy: -rise)
            box(top: top, drop: rise, color: Color(red: 0.36, green: 0.38, blue: 0.44), in: &context)
        }
    }

    /// A block: its top, and the front face below it.
    private func box(top: CGRect, drop: CGFloat, color: Color, in context: inout GraphicsContext) {
        let face = CGRect(x: top.minX, y: top.maxY, width: top.width, height: drop)
        context.fill(Path(face), with: .color(color))
        context.fill(Path(face), with: .color(.black.opacity(0.4)))
        context.fill(Path(top), with: .color(color))
        context.stroke(Path(top), with: .color(.white.opacity(0.18)), lineWidth: 0.5)
    }

    // MARK: - Markers

    private func drawMarkers(_ coord: Coord, isOnPath: Bool, in context: inout GraphicsContext) {
        let ground = layout.ground(coord)
        for side in Side.allCases where view.spawns[side.rawValue].contains(coord) {
            guard view.tile(at: coord) != nil else { continue }
            context.fill(Path(ground), with: .color(side.color.opacity(0.14)))
        }
        switch view.objective {
        case .elimination:
            break
        case .kingOfTheHill(let hill) where hill.zone.contains(coord):
            context.fill(Path(ground), with: .color(Theme.accent.opacity(0.28)))
            context.stroke(Path(ground.insetBy(dx: 1, dy: 1)), with: .color(Theme.accent), lineWidth: 1)
        case .extraction(let payload) where payload.position == coord && payload.carrierID == nil:
            symbol("shippingbox.fill", in: ground.insetBy(dx: size * 0.15, dy: size * 0.15),
                   color: Theme.accent, context: &context)
        case .extraction(let payload) where payload.position == coord && unit(at: coord) == nil:
            // The tracker shows a carrier that is out of sight.
            symbol("location.circle.fill", in: ground.insetBy(dx: size * 0.1, dy: size * 0.1),
                   color: Theme.bad, context: &context)
        case .sabotage(let sabotage):
            if let owner = Side.allCases.first(where: { sabotage.devices[$0.rawValue] == coord }) {
                let box = ground.insetBy(dx: size * 0.2, dy: size * 0.2).offsetBy(dx: 0, dy: -layout.lift / 2)
                symbol("bolt.fill", in: box, color: owner.color, context: &context)
            }
        default:
            break
        }

        if moves[coord] != nil {
            let spot = Path(roundedRect: ground.insetBy(dx: size * 0.08, dy: size * 0.08), cornerRadius: size * 0.15)
            context.fill(spot, with: .color(.white.opacity(isOnPath ? 0.6 : 0.22)))
        } else if isOnPath {
            context.fill(Path(ground), with: .color(.white.opacity(0.4)))
        }
    }

    private func drawCost(_ ap: Int, at coord: Coord, in context: inout GraphicsContext) {
        let ground = layout.ground(coord)
        context.stroke(Path(ground.insetBy(dx: 1, dy: 1)), with: .color(Theme.accent), lineWidth: 2)
        context.draw(
            Text("\(ap)").font(.system(size: size * 0.6, weight: .bold)).foregroundStyle(.black),
            at: CGPoint(x: ground.midX, y: ground.midY))
    }

    // MARK: - Units

    /// The first side is round and the second is square, so colour is not the only cue.
    private func draw(_ unit: BattleUnit, in context: inout GraphicsContext) {
        let ground = layout.ground(unit.position)
        let body = ground.insetBy(dx: size * 0.1, dy: size * 0.1).offsetBy(dx: 0, dy: -size * 0.12)
        let shape = unit.side == .first
            ? Path(ellipseIn: body) : Path(roundedRect: body, cornerRadius: size * 0.14)

        context.fill(Path(ellipseIn: CGRect(
            x: ground.minX + size * 0.1, y: ground.midY + size * 0.08, width: size * 0.8, height: size * 0.36
        )), with: .color(.black.opacity(0.35)))
        context.fill(shape, with: .color(unit.side.color))
        let isMarked = unit.id == selectedUnitID || unit.id == targetID
        context.stroke(shape, with: .color(isMarked ? .white : .black.opacity(0.6)), lineWidth: isMarked ? 2.5 : 1)
        symbol(unit.kind.symbol, in: body.insetBy(dx: size * 0.17, dy: size * 0.17), color: .black, context: &context)

        // Health, one mark per point.
        let total = unit.stats.maxHealth
        let width = size * 0.84 / CGFloat(total)
        for i in 0..<total {
            let mark = CGRect(x: ground.minX + size * 0.08 + CGFloat(i) * width, y: ground.maxY - size * 0.15,
                              width: width - 1, height: size * 0.12)
            context.fill(Path(mark), with: .color(i < unit.health ? Theme.good : .black.opacity(0.7)))
        }

        if view.attackOptions.contains(where: { $0.attackerID == selectedUnitID && $0.targetID == unit.id }) {
            context.stroke(Path(ellipseIn: body.insetBy(dx: -3, dy: -3)), with: .color(Theme.bad),
                           style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
        }
        if case .extraction(let payload) = view.objective, payload.carrierID == unit.id {
            let badge = CGRect(x: body.maxX - size * 0.32, y: body.minY - size * 0.1,
                               width: size * 0.42, height: size * 0.42)
            symbol("shippingbox.fill", in: badge, color: Theme.accent, context: &context)
        }
    }

    private func symbol(_ name: String, in rect: CGRect, color: Color, context: inout GraphicsContext) {
        var image = context.resolve(Image(systemName: name))
        image.shading = .color(color)
        let scale = min(rect.width / image.size.width, rect.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        context.draw(image, in: CGRect(
            x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width, height: size.height))
    }
}
