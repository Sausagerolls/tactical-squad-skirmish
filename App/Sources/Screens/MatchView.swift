import SkirmishEngine
import SkirmishLAN
import SwiftUI

struct MatchView: View {
    let model: MatchModel
    let leave: () -> Void

    @State private var showsLog = false
    @State private var showsRules = false
    @State private var confirmsSurrender = false
    @State private var confirmsEndTurn = false
    @State private var hidesResult = false
    @Environment(\.scenePhase) private var scenePhase

    private var view: PlayerView { model.view }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                header
                if let notice { noticeBar(notice) }
                BoardView(model: model)
                    .overlay(alignment: .top) { LatestEvents(model: model) }
                UnitPanel(model: model) {
                    if view.ap >= 2, view.ownUnits.contains(where: { $0.isAlive && view.apAvailable(to: $0) > 0 }) {
                        confirmsEndTurn = true
                    } else {
                        model.endTurn()
                    }
                }
            }
            .background(Theme.background)
            // Nothing of the next player's screen may show while the device changes hands.
            .opacity(model.handover == nil ? 1 : 0)
            .accessibilityHidden(model.handover != nil)

            if let side = model.handover {
                HandoverView(name: view.names[side.rawValue], side: side, leave: leave) { model.acceptHandover() }
            } else if let result = view.result, !hidesResult {
                ResultView(result: result, model: model, leave: leave) { hidesResult = true }
            }
        }
        .sheet(isPresented: $showsLog) { LogView(view: view) }
        .sheet(isPresented: $showsRules) { NavigationStack { RulesView() } }
        .confirmationDialog("End your turn?", isPresented: $confirmsEndTurn, titleVisibility: .visible) {
            Button("End turn") { model.endTurn() }
        } message: {
            Text("You have \(view.ap) AP left.")
        }
        .alert("Surrender this match?", isPresented: $confirmsSurrender) {
            Button("Surrender", role: .destructive) { model.surrender() }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { model.appBecameActive() } }
    }

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(view.isMyTurn ? "\(view.names[view.side.rawValue]), your turn"
                    : view.result == nil ? "\(view.names[view.activeSide.rawValue])'s turn" : "Match over")
                    .font(.headline)
                    .foregroundStyle(view.activeSide.color)
                Label(objectiveText, systemImage: view.objective.kind.symbol)
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if view.isMyTurn {
                VStack(spacing: 0) {
                    Text("\(view.ap)").font(.title2.bold().monospacedDigit())
                    Text("AP").font(.caption2).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(view.ap) AP left")
            }
            Menu {
                Button("Combat log", systemImage: "list.bullet") { showsLog = true }
                Button("How to play", systemImage: "book") { showsRules = true }
                if view.result == nil {
                    Button("Surrender", systemImage: "flag", role: .destructive) { confirmsSurrender = true }
                }
                Button("Leave", systemImage: "rectangle.portrait.and.arrow.right", action: leave)
            } label: {
                Image(systemName: "ellipsis.circle").font(.title2).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Menu")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }

    private var objectiveText: String {
        let me = view.side.rawValue, other = view.side.opponent.rawValue
        switch view.objective {
        case .elimination:
            return "Defeat the enemy squad"
        case .kingOfTheHill(let hill):
            return "Hill: you \(hill.held[me]), enemy \(hill.held[other]), of \(Rules.hillGoal)"
        case .extraction(let payload):
            guard let carrier = payload.carrierID else { return "Pick up the payload" }
            return view.ownUnits.contains { $0.id == carrier }
                ? "Carry the payload to your start area" : "The enemy has the payload"
        case .sabotage(let sabotage):
            return "Charges: you \(sabotage.damage[other]), enemy \(sabotage.damage[me]), of \(Rules.sabotageGoal)"
        }
    }

    private var notice: String? {
        guard view.result == nil else { return nil }
        switch model.connection {
        case .passAndPlay: return nil
        case .host(let host):
            return host.isGuestConnected ? nil : "\(view.names[1]) is not connected. They can join again from their app."
        case .guest(let guest):
            return guest.status == .reconnecting ? "Connection lost. Trying to reconnect…" : nil
        }
    }

    private func noticeBar(_ text: String) -> some View {
        Label(text, systemImage: "wifi.exclamationmark")
            .font(.footnote.bold())
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .padding(8)
            .background(Theme.accent)
    }
}

/// What just happened, on top of the board.
private struct LatestEvents: View {
    let model: MatchModel
    @State private var isVisible = true

    private var lines: [LogLine] {
        model.view.log.dropFirst(model.firstNewLogEntry).filter {
            if case .turnStarted = $0.event { return false }
            if case .unitMoved(let unit, _) = $0.event { return unit.side != model.view.side }
            return true
        }
        .suffix(5).map { LogLine($0.event, for: model.view) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in LogRow(line: line) }
        }
        .padding(10)
        .background(.black.opacity(0.78), in: .rect(cornerRadius: 12))
        .padding(8)
        .opacity(isVisible && !lines.isEmpty ? 1 : 0)
        .allowsHitTesting(false)
        .task(id: "\(model.view.side) \(model.view.log.count) \(model.handover == nil)") {
            withAnimation { isVisible = true }
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { withAnimation { isVisible = false } }
        }
    }
}

private struct LogRow: View {
    let line: LogLine

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(line.text).font(.subheadline.bold()).foregroundStyle(line.color)
            if let detail = line.detail { Text(detail).font(.caption).foregroundStyle(.secondary) }
        }
    }
}

struct LogView: View {
    let view: PlayerView
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(Array(view.log.enumerated().reversed()), id: \.offset) { _, entry in
                LogRow(line: LogLine(entry.event, for: view))
            }
            .navigationTitle("Combat log")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

struct HandoverView: View {
    let name: String
    let side: Side
    let leave: () -> Void
    let accept: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "hand.raised.fill").font(.system(size: 60)).foregroundStyle(side.color)
            Text("Pass the device to \(name)").font(.title.bold()).multilineTextAlignment(.center)
            Text("The other player should look away.").foregroundStyle(.secondary)
            Spacer()
            Button("I am \(name)", action: accept).buttonStyle(PrimaryButtonStyle())
            Button("Leave match", action: leave).padding(8)
        }
        .padding(24)
        .screen()
    }
}

private struct ResultView: View {
    let result: MatchResult
    let model: MatchModel
    let leave: () -> Void
    let showBoard: () -> Void

    private var title: String {
        if model.isPassAndPlay { return "\(model.view.names[result.winner.rawValue]) wins" }
        return result.winner == model.view.side ? "Victory" : "Defeat"
    }

    private var reason: String {
        switch result.reason {
        case .elimination: "The enemy squad was defeated."
        case .objective: "The objective was completed."
        case .surrender: "\(model.view.names[result.winner.opponent.rawValue]) surrendered."
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "trophy.fill").font(.system(size: 48)).foregroundStyle(result.winner.color)
            Text(title).font(.title.bold())
            Text(reason).foregroundStyle(.secondary)
            Button("Back to menu", action: leave).buttonStyle(PrimaryButtonStyle())
            Button("Look at the board", action: showBoard).padding(6)
        }
        .padding(12)
        .panel()
        .frame(maxWidth: 360)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.6))
    }
}
