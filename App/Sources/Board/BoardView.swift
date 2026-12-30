import SkirmishEngine
import SwiftUI

/// The board with pan, pinch and tap.
struct BoardView: View {
    let model: MatchModel

    @State private var zoom: CGFloat = 1
    @State private var offset = CGSize.zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var drag = CGSize.zero

    private static let zoomRange: ClosedRange<CGFloat> = 1...3.5

    var body: some View {
        GeometryReader { proxy in
            let fitted = BoardLayout.tileSize(fitting: proxy.size, view: model.view)
            let scale = clamp(zoom * pinch, to: Self.zoomRange)
            // Drawing at the final size keeps the board sharp at every zoom level.
            let layout = BoardLayout(view: model.view, tileSize: fitted * scale)
            let shift = limited(
                CGSize(width: offset.width * scale / zoom + drag.width,
                       height: offset.height * scale / zoom + drag.height),
                board: layout.size, in: proxy.size)

            BoardCanvas(
                layout: layout, selectedUnitID: model.selectedUnitID, targetID: model.targetID,
                moves: model.moves, plannedTile: model.plannedTile
            )
            .offset(shift)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .contentShape(.rect)
            .gesture(SpatialTapGesture().onEnded { tap in
                let point = CGPoint(
                    x: tap.location.x - shift.width - (proxy.size.width - layout.size.width) / 2,
                    y: tap.location.y - shift.height - (proxy.size.height - layout.size.height) / 2)
                if let coord = layout.coord(at: point) { model.tap(coord) }
            })
            .simultaneousGesture(DragGesture(minimumDistance: 8)
                .updating($drag) { value, state, _ in state = value.translation }
                .onEnded { value in
                    offset = limited(
                        CGSize(width: offset.width + value.translation.width,
                               height: offset.height + value.translation.height),
                        board: layout.size, in: proxy.size)
                })
            .simultaneousGesture(MagnifyGesture()
                .updating($pinch) { value, state, _ in state = value.magnification }
                .onEnded { value in
                    let new = clamp(zoom * value.magnification, to: Self.zoomRange)
                    offset = limited(
                        CGSize(width: offset.width * new / zoom, height: offset.height * new / zoom),
                        board: BoardLayout(view: model.view, tileSize: fitted * new).size, in: proxy.size)
                    zoom = new
                })
        }
        .clipped()
        .background(.black)
        .sensoryFeedback(.selection, trigger: model.selectedUnitID)
        .sensoryFeedback(.impact, trigger: model.view.log.count)
    }

    private func clamp(_ value: CGFloat, to range: ClosedRange<CGFloat>) -> CGFloat {
        min(max(value, range.lowerBound), range.upperBound)
    }

    /// Stops the board from being dragged out of view.
    private func limited(_ shift: CGSize, board: CGSize, in area: CGSize) -> CGSize {
        let x = max(0, (board.width - area.width) / 2), y = max(0, (board.height - area.height) / 2)
        return CGSize(width: clamp(shift.width, to: -x...x), height: clamp(shift.height, to: -y...y))
    }
}
