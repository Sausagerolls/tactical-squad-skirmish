import Foundation
import Network
import Observation
import SkirmishEngine

/// Announces a match on the local network and talks to one guest. The host
/// device holds the match; the guest only ever gets its own `PlayerView`.
@MainActor
@Observable
public final class LANHost {
    public struct Guest: Codable, Sendable, Equatable {
        public let key: String
        public let setup: PlayerSetup
    }

    /// Whoever asked to play. Stays set when the guest loses the connection.
    public private(set) var guest: Guest?
    public private(set) var isGuestConnected = false
    /// Set when the network is unavailable, for example without permission.
    public private(set) var problem: String?
    @ObservationIgnored public var onAction: (PlayerAction) -> Void = { _ in }

    private let name: String
    @ObservationIgnored private var listener: NWListener?
    @ObservationIgnored private var peer: Peer<GuestMessage>?
    /// Connections that have not said hello yet.
    @ObservationIgnored private var strangers: [Peer<GuestMessage>] = []
    /// The latest view for the guest, once the match has started.
    @ObservationIgnored private var view: PlayerView?

    /// Pass the `guest` and `view` of a saved match to let the same guest come back.
    public init(name: String, guest: Guest? = nil, view: PlayerView? = nil) {
        self.name = name
        self.guest = guest
        self.view = view
    }

    /// Port that the listener uses, for tests.
    var port: NWEndpoint.Port? { listener?.port }

    public func start() {
        guard listener == nil else { return }
        do {
            let listener = try NWListener(using: .skirmish)
            listener.service = .init(name: name, type: LANProtocol.serviceType)
            listener.newConnectionHandler = { [weak self] connection in
                MainActor.assumeIsolated { self?.accept(connection) }
            }
            listener.stateUpdateHandler = { [weak self] state in
                MainActor.assumeIsolated { self?.listenerChanged(state) }
            }
            listener.start(queue: .main)
            self.listener = listener
        } catch {
            problem = error.localizedDescription
        }
    }

    public func stop() {
        listener?.cancel()
        listener = nil
        strangers.forEach { $0.close() }
        strangers = []
        peer?.close()
        peer = nil
        isGuestConnected = false
    }

    /// iOS stops the listener while the app is in the background.
    public func resume() {
        guard problem != nil || listener == nil else { return }
        listener?.cancel()
        listener = nil
        problem = nil
        start()
    }

    public func declineGuest() {
        peer?.send(HostMessage.refused(.declined))
        peer?.close()
        peer = nil
        guest = nil
        isGuestConnected = false
    }

    public func send(_ view: PlayerView) {
        self.view = view
        peer?.send(HostMessage.view(view))
    }

    private func listenerChanged(_ state: NWListener.State) {
        switch state {
        case .ready: problem = nil
        case .waiting(let error), .failed(let error): problem = error.localizedDescription
        default: break
        }
    }

    private func accept(_ connection: NWConnection) {
        let peer = Peer<GuestMessage>(connection)
        guard strangers.count < 8 else { return connection.cancel() }
        strangers.append(peer)
        peer.onMessage = { [weak self, weak peer] message in
            if let self, let peer { self.receive(message, from: peer) }
        }
        peer.onClose = { [weak self, weak peer] in
            guard let self else { return }
            self.strangers.removeAll { $0 === peer }
            if self.peer === peer {
                self.peer = nil
                self.isGuestConnected = false
                // Before the match starts, there is nothing to come back to.
                if self.view == nil { self.guest = nil }
            }
        }
        peer.start()
    }

    private func receive(_ message: GuestMessage, from peer: Peer<GuestMessage>) {
        switch message {
        case .hello(let version, let key, let name, let squad):
            guard peer !== self.peer else { return }
            strangers.removeAll { $0 === peer }
            if let refusal = refusal(version: version, key: key, squad: squad) {
                peer.send(HostMessage.refused(refusal))
                return peer.close()
            }
            // The same guest again: the old connection is dead, even if this side has not noticed.
            self.peer?.close()
            self.peer = peer
            isGuestConnected = true
            if let view {
                peer.send(HostMessage.view(view))
            } else {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                guest = Guest(key: key, setup: PlayerSetup(
                    name: trimmed.isEmpty ? "Guest" : String(trimmed.prefix(LANProtocol.maxNameLength)),
                    squad: squad))
                peer.send(HostMessage.waiting)
            }
        case .action(let action):
            if peer === self.peer, view != nil { onAction(action) }
        }
    }

    private func refusal(version: Int, key: String, squad: [UnitKind]) -> Refusal? {
        if version != LANProtocol.version { return .differentVersion }
        if let guest, guest.key != key { return .busy }
        if view == nil, !Rules.isValidSquad(squad) { return .invalidSquad }
        return nil
    }
}
