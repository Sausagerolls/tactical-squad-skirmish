import Foundation
import Network
import Testing
@testable import SkirmishEngine
@testable import SkirmishLAN

struct FrameTests {
    @Test func reassemblesSplitAndJoinedMessages() throws {
        let stream = FrameReader.frame(Data("one".utf8)) + FrameReader.frame(Data()) + FrameReader.frame(Data("two".utf8))
        for size in [1, 3, 5, stream.count] {
            var reader = FrameReader()
            var frames: [Data] = []
            for start in stride(from: 0, to: stream.count, by: size) {
                frames += try reader.append(stream[start..<min(start + size, stream.count)])
            }
            #expect(frames.map { String(decoding: $0, as: UTF8.self) } == ["one", "", "two"])
        }
    }

    @Test func rejectsHugeMessages() {
        var reader = FrameReader()
        #expect(throws: FrameReader.TooLong.self) { try reader.append(Data([255, 255, 255, 255])) }
    }
}

/// Runs a real host and guest over the loopback interface.
@MainActor
@Suite(.serialized)
struct LANTests {
    let setup = PlayerSetup(name: "  Guest  ", squad: [.scout, .rifleman])

    private func until(_ what: String, _ condition: () -> Bool) async throws {
        for _ in 0..<500 where !condition() { try await Task.sleep(for: .milliseconds(10)) }
        try #require(condition(), "timed out: \(what)")
    }

    private func startedHost(_ host: LANHost) async throws -> NWEndpoint {
        host.start()
        try await until("listening") { (host.port?.rawValue ?? 0) != 0 }
        return .hostPort(host: "127.0.0.1", port: host.port!)
    }

    private func newGame(_ guest: PlayerSetup) throws -> GameState {
        try GameState(players: [.init(name: "Host", squad: [.scout]), guest], objective: .elimination, seed: 3)
    }

    @Test func playsAndComesBack() async throws {
        let host = LANHost(name: "Test match")
        defer { host.stop() }
        let endpoint = try await startedHost(host)
        let guest = LANGuest(key: "k1")
        guest.join(endpoint, as: setup)
        try await until("guest waits") { guest.status == .waiting }
        #expect(host.guest == .init(key: "k1", setup: .init(name: "Guest", squad: setup.squad)))

        var game = try newGame(host.guest!.setup)
        var received = 0
        host.onAction = { action in
            received += 1
            try? game.apply(action, by: .second)
            host.send(game.view(for: .second))
        }
        host.send(game.view(for: .second))
        try await until("first view") { guest.view != nil }
        #expect(guest.view?.side == .second && guest.view?.isMyTurn == false)

        guest.send(.endTurn) // Not the guest's turn, so nothing changes.
        try await until("early action") { received == 1 }
        #expect(game.turn == 1)
        try game.apply(.endTurn, by: .first)
        host.send(game.view(for: .second))
        try await until("guest's turn") { guest.view?.isMyTurn == true }
        guest.send(.endTurn)
        try await until("host's turn") { game.turn == 3 && guest.view?.turn == 3 }

        // Someone else cannot take the seat.
        let stranger = LANGuest(key: "k2")
        stranger.join(endpoint, as: setup)
        try await until("refused") { stranger.status == .refused(.busy) }

        // The same device can, after its app restarts.
        guest.leave()
        try await until("host notices") { !host.isGuestConnected }
        #expect(host.guest != nil)
        let again = LANGuest(key: "k1")
        again.join(endpoint, as: setup)
        try await until("view again") { again.view?.turn == 3 }
        #expect(host.isGuestConnected)

        // The host app goes away during the match.
        host.stop()
        try await until("reconnecting") { again.status == .reconnecting }
        #expect(again.view != nil)
        again.leave()
    }

    @Test func refusesABadSquadAndADecline() async throws {
        let host = LANHost(name: "Test match 2")
        defer { host.stop() }
        let endpoint = try await startedHost(host)
        let guest = LANGuest(key: "k1")
        guest.join(endpoint, as: .init(name: "G", squad: [.heavy, .heavy, .heavy]))
        try await until("bad squad") { guest.status == .refused(.invalidSquad) }
        guest.join(endpoint, as: setup)
        try await until("waiting") { host.guest != nil }
        host.declineGuest()
        try await until("declined") { guest.status == .refused(.declined) }
        #expect(host.guest == nil)
    }

    @Test func findsMatchesByName() async throws {
        let name = "Test \(UUID().uuidString.prefix(8))"
        let host = LANHost(name: name)
        defer { host.stop() }
        host.start()
        let guest = LANGuest(key: "k1")
        guest.startBrowsing()
        defer { guest.stopBrowsing() }
        try await until("found") { guest.matches.contains { $0.name == name } }
        guest.join(guest.matches.first { $0.name == name }!, as: setup)
        try await until("joined") { host.guest != nil }
        guest.leave()
    }
}
