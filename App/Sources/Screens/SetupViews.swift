import SkirmishEngine
import SwiftUI

/// Name and squad of one player, within the point cap.
struct SquadEditor: View {
    @Binding var setup: PlayerSetup

    private var points: Int { Rules.cost(of: setup.squad) }

    private func canAdd(_ kind: UnitKind) -> Bool {
        setup.squad.count < Rules.maxSquadSize && points + kind.stats.cost <= Rules.squadCap
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Name", text: $setup.name)
                .textFieldStyle(.roundedBorder)
                .onChange(of: setup.name) { _, name in
                    if name.count > 24 { setup.name = String(name.prefix(24)) }
                }
            HStack {
                Text("Squad").font(.headline)
                Spacer()
                Text("\(points) of \(Rules.squadCap) points").monospacedDigit().foregroundStyle(.secondary)
            }
            ProgressView(value: Double(points), total: Double(Rules.squadCap))
            ForEach(UnitKind.allCases) { kind in
                row(kind)
                if kind != UnitKind.allCases.last { Divider() }
            }
        }
        .panel()
    }

    private func row(_ kind: UnitKind) -> some View {
        let count = setup.squad.count { $0 == kind }
        let stats = kind.stats
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: kind.symbol).font(.title3).foregroundStyle(Theme.accent).frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(stats.name) · \(stats.cost)").font(.subheadline.bold())
                Text(stats.summary).font(.caption).foregroundStyle(.secondary)
                Text("Health \(stats.maxHealth) · Sight \(stats.sight) · Range \(stats.range) · Damage \(stats.damage) · \(stats.movePerAP) tiles per AP")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                button("minus.circle.fill", "Remove \(stats.name)", isEnabled: count > 0) {
                    setup.squad.remove(at: setup.squad.lastIndex(of: kind)!)
                }
                Text("\(count)").font(.headline.monospacedDigit()).frame(minWidth: 16)
                button("plus.circle.fill", "Add \(stats.name)", isEnabled: canAdd(kind)) {
                    setup.squad.append(kind)
                }
            }
        }
    }

    private func button(
        _ symbol: String, _ label: String, isEnabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.title2).frame(width: 34, height: 40) }
            .buttonStyle(.borderless)
            .disabled(!isEnabled)
            .accessibilityLabel(label)
    }
}

struct ObjectivePicker: View {
    @Binding var objective: ObjectiveKind

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Objective").font(.headline)
                Spacer()
                Picker("Objective", selection: $objective) {
                    ForEach(ObjectiveKind.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden()
            }
            Text(objective.summary).font(.subheadline).foregroundStyle(.secondary)
            Text("Defeating the whole enemy squad always wins.").font(.caption).foregroundStyle(.secondary)
        }
        .panel()
    }
}

extension PlayerSetup {
    /// The setup with a usable name.
    func named(_ fallback: String) -> PlayerSetup {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return PlayerSetup(name: trimmed.isEmpty ? fallback : trimmed, squad: squad)
    }
}

struct PassAndPlayView: View {
    let start: (MatchModel) -> Void

    @AppStorage("objective") private var objective = ObjectiveKind.elimination
    @State private var setups = Side.allCases.map { MatchStorage.setup(for: $0) }
    @State private var side = Side.first

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ObjectivePicker(objective: $objective)
                Picker("Player", selection: $side) {
                    ForEach(Side.allCases, id: \.self) { Text(setups[$0.rawValue].name).tag($0) }
                }
                .pickerStyle(.segmented)
                SquadEditor(setup: $setups[side.rawValue])
                Button("Start match", action: startMatch)
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!setups.allSatisfy { Rules.isValidSquad($0.squad) })
            }
            .padding(16)
        }
        .screen()
        .navigationTitle("Pass and play")
    }

    private func startMatch() {
        let players = Side.allCases.map { setups[$0.rawValue].named("Player \($0.rawValue + 1)") }
        for side in Side.allCases { MatchStorage.save(players[side.rawValue], for: side) }
        if let game = try? GameState(players: players, objective: objective, seed: .random(in: 0 ... .max)) {
            start(MatchModel(passAndPlay: game))
        }
    }
}
