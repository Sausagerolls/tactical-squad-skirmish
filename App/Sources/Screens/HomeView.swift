import SkirmishEngine
import SkirmishLAN
import SwiftUI

struct HomeView: View {
    private enum Screen: Hashable { case passAndPlay, host, join, rules }

    @State private var path: [Screen] = []
    @State private var match: MatchModel?
    @State private var saved: MatchStorage.SavedMatch?
    @State private var confirmsReplacing: Screen?

    var body: some View {
        if let match {
            MatchView(model: match) {
                match.leave()
                self.match = nil
                path = []
            }
        } else {
            NavigationStack(path: $path) {
                menu.navigationDestination(for: Screen.self) { screen in
                    switch screen {
                    case .passAndPlay: PassAndPlayView { match = $0 }
                    case .host: HostView { match = $0 }
                    case .join: JoinView { match = $0 }
                    case .rules: RulesView()
                    }
                }
            }
            .onAppear { saved = MatchStorage.load() }
        }
    }

    private var menu: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "scope")
                .font(.system(size: 64, weight: .light))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            Text("Tactical Squad Skirmish")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
            Text("Two squads, one map, and only what your units can see.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()

            if let saved {
                Button { resume(saved) } label: {
                    Label(saved.guest == nil ? "Continue match" : "Continue hosted match", systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            row("Pass and play", "Two players share this device", "iphone.gen3", .passAndPlay)
            row("Host a LAN match", "Play against a device near you", "wifi", .host)
            row("Join a LAN match", "Find a match on your network", "magnifyingglass", .join)
            row("How to play", nil, "book.fill", .rules)
        }
        .padding(20)
        .screen()
        .alert("Replace your saved match?", isPresented: .init(
            get: { confirmsReplacing != nil }, set: { if !$0 { confirmsReplacing = nil } }
        ), presenting: confirmsReplacing) { screen in
            Button("Set up a new match", role: .destructive) { path = [screen] }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Starting a new match deletes the one in progress.")
        }
    }

    private func row(_ title: String, _ subtitle: String?, _ symbol: String, _ screen: Screen) -> some View {
        Button {
            let replaces = screen == .passAndPlay || screen == .host
            if replaces, saved != nil { confirmsReplacing = screen } else { path = [screen] }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.title2).foregroundStyle(Theme.accent).frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.secondary) }
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .panel()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func resume(_ saved: MatchStorage.SavedMatch) {
        if let guest = saved.guest {
            let host = LANHost(
                name: saved.game.view(for: .first).names[0], guest: guest, view: saved.game.view(for: .second))
            host.start()
            match = MatchModel(host: host, game: saved.game)
        } else {
            match = MatchModel(passAndPlay: saved.game)
        }
    }
}
