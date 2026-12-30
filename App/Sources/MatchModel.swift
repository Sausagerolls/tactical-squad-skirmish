import Foundation
import Observation
import SkirmishEngine
import SkirmishLAN

/// Runs one match for the screen, whichever way it is played. Screens read only
/// `view`, so they cannot show anything that the player should not know.
@MainActor
@Observable
final class MatchModel: Identifiable {
    enum Connection {
        case passAndPlay
        case host(LANHost)
        case guest(LANGuest)
    }

    let connection: Connection
    private(set) var view: PlayerView
    /// In pass-and-play, the player who has to take the device before play goes on.
    private(set) var handover: Side?
    /// Log entries that the player has not been shown yet start here.
    private(set) var firstNewLogEntry = 0

    var selectedUnitID: Int? { didSet { plannedTile = nil; targetID = nil } }
    /// Tile that the selected unit moves to when the player confirms.
    private(set) var plannedTile: Coord?
    private(set) var targetID: Int?
    private(set) var moves: [Coord: MoveOption] = [:]
    /// On a guest device, true from sending an action until the host answers.
    /// Stops a double tap from acting twice.
    private var isWaitingForHost = false

    /// Nil on a guest device: only the host has the full state.
    @ObservationIgnored private var game: GameState?

    var isPassAndPlay: Bool { if case .passAndPlay = connection { true } else { false } }

    init(passAndPlay game: GameState) {
        connection = .passAndPlay
        self.game = game
        view = game.view(for: game.activeSide)
        handover = game.result == nil ? game.activeSide : nil
        save()
    }

    init(host: LANHost, game: GameState) {
        connection = .host(host)
        self.game = game
        view = game.view(for: .first)
        host.onAction = { [weak self] in self?.apply($0, by: .second) }
        host.send(game.view(for: .second))
        save()
    }

    init(guest: LANGuest, view: PlayerView) {
        connection = .guest(guest)
        self.view = view
        guest.onView = { [weak self] in self?.show($0) }
    }

    // MARK: - Selection

    var selectedUnit: BattleUnit? {
        view.ownUnits.first { $0.id == selectedUnitID && $0.isAlive }
    }

    var plannedMove: MoveOption? { plannedTile.flatMap { moves[$0] } }

    var target: BattleUnit? { target(withID: targetID) }

    private func target(withID id: Int?) -> BattleUnit? {
        view.enemies.first { $0.id == id }
    }

    var selectedAttack: AttackOption? {
        view.attackOptions.first { $0.attackerID == selectedUnitID && $0.targetID == targetID }
    }

    func tap(_ coord: Coord) {
        if let unit = view.ownUnits.first(where: { $0.isAlive && $0.position == coord }) {
            select(unit.id == selectedUnitID ? nil : unit.id)
        } else if let enemy = view.enemies.first(where: { $0.position == coord }) {
            plannedTile = nil
            targetID = enemy.id == targetID ? nil : enemy.id
        } else if moves[coord] != nil {
            targetID = nil
            // The first tap shows the path and the cost. The second one confirms.
            if plannedTile == coord { confirmMove() } else { plannedTile = coord }
        } else if plannedTile != nil || targetID != nil {
            plannedTile = nil
            targetID = nil
        } else {
            select(nil)
        }
    }

    private func select(_ id: Int?) {
        selectedUnitID = id
        moves = selectedUnit.map(view.moves) ?? [:]
    }

    // MARK: - Actions

    func confirmMove() {
        guard let unit = selectedUnit, let move = plannedMove else { return }
        plannedTile = nil
        perform(.move(unitID: unit.id, path: move.path))
    }

    func attack() {
        guard let option = selectedAttack else { return }
        perform(.attack(unitID: option.attackerID, targetID: option.targetID))
    }

    func interact() {
        guard let unit = selectedUnit else { return }
        perform(.interact(unitID: unit.id))
    }

    func endTurn() { perform(.endTurn) }
    func surrender() { perform(.surrender) }

    func acceptHandover() {
        handover = nil
    }

    private func perform(_ action: PlayerAction) {
        if case .guest(let guest) = connection {
            guard !isWaitingForHost, guest.status == .playing else { return }
            isWaitingForHost = true
            guest.send(action)
        } else {
            apply(action, by: view.side)
        }
    }

    private func apply(_ action: PlayerAction, by side: Side) {
        guard var game else { return }
        guard (try? game.apply(action, by: side)) != nil else {
            // The guest acted on an old view, and waits for an answer.
            if case .host(let host) = connection, side == .second { host.send(game.view(for: .second)) }
            return
        }
        self.game = game
        switch connection {
        case .passAndPlay:
            if game.result == nil, game.activeSide != view.side {
                handover = game.activeSide
                select(nil)
                show(game.view(for: game.activeSide))
            } else {
                show(game.view(for: view.side))
            }
        case .host(let host):
            host.send(game.view(for: .second))
            show(game.view(for: .first))
        case .guest:
            break
        }
        save()
    }

    private func show(_ new: PlayerView) {
        if new.side == view.side, new.log.count >= view.log.count {
            if new.log.count > view.log.count { firstNewLogEntry = view.log.count }
        } else {
            // Another player takes the device: start from the end of that player's last turn.
            firstNewLogEntry = new.log.lastIndex {
                $0.event == .turnStarted(side: new.side.opponent)
            } ?? 0
        }
        view = new
        isWaitingForHost = false
        // Keeps the target while it stays in sight, so that the player can shoot again.
        let previousTarget = targetID
        select(selectedUnit?.id)
        if target(withID: previousTarget) != nil { targetID = previousTarget }
    }

    private func save() {
        guard let game else { return }
        if game.result != nil {
            MatchStorage.clear()
        } else if case .host(let host) = connection {
            MatchStorage.save(.init(game: game, guest: host.guest))
        } else {
            MatchStorage.save(.init(game: game, guest: nil))
        }
    }

    // MARK: - Life cycle

    func appBecameActive() {
        switch connection {
        case .passAndPlay: break
        case .host(let host): host.resume()
        case .guest(let guest): guest.resume()
        }
    }

    func leave() {
        switch connection {
        case .passAndPlay: break
        case .host(let host): host.stop()
        case .guest(let guest): guest.leave()
        }
    }
}
