import SkirmishEngine
import SkirmishLAN
import SwiftUI

private struct ProblemText: View {
    let problem: String

    var body: some View {
        Label("The local network is not available. Turn on Wi-Fi, and allow Local Network for this app in Settings. (\(problem))",
              systemImage: "wifi.exclamationmark")
            .font(.footnote)
            .foregroundStyle(Theme.bad)
            .panel()
    }
}

struct HostView: View {
    let start: (MatchModel) -> Void

    @AppStorage("objective") private var objective = ObjectiveKind.elimination
    @State private var setup = MatchStorage.setup(for: .first)
    @State private var host: LANHost?
    @State private var didStart = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let host {
                    lobby(host)
                } else {
                    ObjectivePicker(objective: $objective)
                    SquadEditor(setup: $setup)
                    Button("Open match", action: open)
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(!Rules.isValidSquad(setup.squad))
                }
            }
            .padding(16)
        }
        .screen()
        .navigationTitle("Host a LAN match")
        .onDisappear { if !didStart { host?.stop() } }
        .onChange(of: scenePhase) { _, phase in if phase == .active { host?.resume() } }
    }

    @ViewBuilder private func lobby(_ host: LANHost) -> some View {
        VStack(spacing: 10) {
            Label(objective.title, systemImage: objective.symbol).font(.headline)
            if let guest = host.guest {
                Text("\(guest.setup.name) wants to play").font(.title3.bold())
                Button("Start match") { startMatch(host, guest) }.buttonStyle(PrimaryButtonStyle())
                Button("Decline", role: .destructive) { host.declineGuest() }.padding(8)
            } else {
                ProgressView().padding(8)
                Text("Waiting for another player").font(.title3.bold())
                Text("On the other device, choose Join a LAN match and pick “\(setup.name)”. Both devices must be on the same network.")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .panel()
        if let problem = host.problem { ProblemText(problem: problem) }
        Button("Change setup") {
            host.stop()
            self.host = nil
        }
    }

    private func open() {
        setup = setup.named("Host")
        MatchStorage.save(setup, for: .first)
        let host = LANHost(name: setup.name)
        host.start()
        self.host = host
    }

    private func startMatch(_ host: LANHost, _ guest: LANHost.Guest) {
        guard let game = try? GameState(
            players: [setup, guest.setup], objective: objective, seed: .random(in: 0 ... .max))
        else { return }
        didStart = true
        start(MatchModel(host: host, game: game))
    }
}

struct JoinView: View {
    let start: (MatchModel) -> Void

    @State private var setup = MatchStorage.setup(for: .first)
    @State private var guest = LANGuest(key: MatchStorage.deviceKey)
    @State private var didStart = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                matches
                if let problem = guest.problem { ProblemText(problem: problem) }
                SquadEditor(setup: $setup).disabled(isJoining)
            }
            .padding(16)
        }
        .screen()
        .navigationTitle("Join a LAN match")
        .onAppear { guest.startBrowsing() }
        .onDisappear {
            guest.stopBrowsing()
            if !didStart { guest.leave() }
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { guest.startBrowsing() } }
        .onChange(of: guest.status) { _, status in
            guard status == .playing, let view = guest.view, !didStart else { return }
            didStart = true
            start(MatchModel(guest: guest, view: view))
        }
    }

    private var isJoining: Bool { guest.status == .connecting || guest.status == .waiting }

    @ViewBuilder private var matches: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                if isJoining || guest.matches.isEmpty { ProgressView() }
            }
            if let message {
                Text(message).font(.subheadline).foregroundStyle(Theme.bad)
            }
            if isJoining {
                Button("Cancel", role: .destructive) { guest.leave() }
            } else {
                ForEach(guest.matches) { match in
                    Button {
                        setup = setup.named("Guest")
                        MatchStorage.save(setup, for: .first)
                        guest.join(match, as: setup)
                    } label: {
                        Label(match.name, systemImage: "wifi")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!Rules.isValidSquad(setup.squad))
                }
                Text("To go back to a match that you left, pick the same host again.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .panel()
    }

    private var title: String {
        switch guest.status {
        case .connecting: "Connecting"
        case .waiting: "Waiting for the host to start"
        default: guest.matches.isEmpty ? "Looking for matches" : "Matches near you"
        }
    }

    private var message: String? {
        switch guest.status {
        case .refused(.busy): "That match already has two players."
        case .refused(.declined): "The host declined."
        case .refused(.differentVersion): "The host has a different version of the app. Update both devices."
        case .refused(.invalidSquad): "The host did not accept your squad."
        case .unreachable: "Could not reach the host."
        default: nil
        }
    }
}
