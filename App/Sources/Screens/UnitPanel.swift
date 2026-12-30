import SkirmishEngine
import SwiftUI

/// The selected unit and what it can do, or the squad when nothing is selected.
struct UnitPanel: View {
    let model: MatchModel
    let endTurn: () -> Void

    private var view: PlayerView { model.view }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content.frame(maxWidth: .infinity, minHeight: 66, alignment: .topLeading)
            HStack(spacing: 10) {
                actions
                Button("End turn", action: endTurn)
                    .buttonStyle(PanelButtonStyle(isMain: model.selectedUnit == nil))
                    .disabled(!view.isMyTurn)
            }
        }
        .padding(12)
        .background(Theme.panel)
    }

    @ViewBuilder private var content: some View {
        if let target = model.target {
            targetInfo(target)
        } else if let unit = model.selectedUnit {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(unit.name) · \(unit.stats.name)").font(.headline)
                Text("Health \(unit.health) of \(unit.stats.maxHealth) · Can use \(view.apAvailable(to: unit)) AP · Range \(unit.stats.range)")
                    .font(.subheadline)
                Text(hint(for: unit)).font(.caption).foregroundStyle(.secondary)
            }
        } else {
            squad
        }
    }

    private func hint(for unit: BattleUnit) -> String {
        if let move = model.plannedMove { return "Moves \(move.path.count) tiles for \(move.ap) AP. Tap again to confirm." }
        if view.attackOptions.contains(where: { $0.attackerID == unit.id }) { return "Tap a marked enemy to aim, or a light tile to move." }
        if !model.moves.isEmpty { return "Tap a light tile to move." }
        return view.isMyTurn ? "This unit is done for the turn." : "Wait for your turn."
    }

    private func targetInfo(_ target: BattleUnit) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Enemy \(target.stats.name.lowercased())").font(.headline).foregroundStyle(target.side.color)
            Text("Health \(target.health) of \(target.stats.maxHealth)").font(.subheadline)
            if let attack = model.selectedAttack, let unit = model.selectedUnit {
                let extras = attack.modifiers.map { ", \($0.value > 0 ? "+" : "−")\(abs($0.value)) \($0.reason.label)" }
                Text("\(attack.hitPercent)% to hit for \(unit.stats.damage). Needs \(attack.threshold) on two dice\(extras.joined()).")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text(noShotReason(target)).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func noShotReason(_ target: BattleUnit) -> String {
        guard let unit = model.selectedUnit else { return "Select one of your units to attack." }
        if view.apAvailable(to: unit) < unit.stats.attackAP { return "\(unit.name) has too little AP to attack." }
        if unit.position.distance(to: target.position) > unit.stats.range { return "Out of range for \(unit.name)." }
        return "\(unit.name) has no clear line to this target."
    }

    private var squad: some View {
        HStack(spacing: 8) {
            ForEach(view.ownUnits) { unit in
                Button { model.tap(unit.position) } label: {
                    VStack(spacing: 3) {
                        Image(systemName: unit.kind.symbol).font(.title3).frame(height: 24)
                        Text(unit.name).font(.caption.bold())
                        Text(unit.isAlive ? "\(unit.health)/\(unit.stats.maxHealth)" : "Out")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: 80, minHeight: 66)
                    .background(.white.opacity(0.07), in: .rect(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .disabled(!unit.isAlive)
                .opacity(!unit.isAlive || (view.isMyTurn && view.apAvailable(to: unit) == 0) ? 0.4 : 1)
            }
        }
    }

    @ViewBuilder private var actions: some View {
        if let unit = model.selectedUnit {
            if model.plannedMove != nil {
                Button("Move") { model.confirmMove() }.buttonStyle(PanelButtonStyle(isMain: true))
            } else if model.selectedAttack != nil {
                Button("Fire · \(unit.stats.attackAP) AP") { model.attack() }.buttonStyle(PanelButtonStyle(isMain: true))
            } else if view.interactors.contains(unit.id) {
                Button(interactTitle) { model.interact() }.buttonStyle(PanelButtonStyle(isMain: true))
            }
        }
    }

    private var interactTitle: String {
        (view.objective.kind == .sabotage ? "Place charge" : "Pick up") + " · \(Rules.interactAP) AP"
    }
}

private struct PanelButtonStyle: ButtonStyle {
    var isMain = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.bold())
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(isMain ? .black : .white)
            .background(isMain ? Theme.accent : .white.opacity(0.14), in: .rect(cornerRadius: 11))
            .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
    }
}
