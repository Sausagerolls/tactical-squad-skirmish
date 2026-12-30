import Foundation
import Network
import Observation
import SkirmishEngine

/// Finds matches on the local network and joins one.
@MainActor
@Observable
public final class LANGuest {
    public struct Match: Identifiable, Hashable, Sendable {
        public let name: String
        let endpoint: NWEndpoint
        public var id: NWEndpoint { endpoint }
    }

    public enum Status: Equatable, Sendable {
        case browsing
        case connecting
        /// The host has to accept.
        case waiting
        case playing
        /// The connection dropped during a match. Tries again until `leave` is called.
        case reconnecting
        case refused(Refusal)
        case unreachable
    }

    public private(set) var matches: [Match] = []
    public private(set) var status = Status.browsing
    public private(set) var view: PlayerView?
    public private(set) var problem: String?
    @ObservationIgnored public var onView: (PlayerView) -> Void = { _ in }

    private let key: String
    @ObservationIgnored private var browser: NWBrowser?
    @ObservationIgnored private var peer: Peer<HostMessage>?
    @ObservationIgnored private var joined: (endpoint: NWEndpoint, setup: PlayerSetup)?
    @ObservationIgnored private var attempt: Task<Void, Never>?

    /// `key` identifies this device to the host. Keep it between launches.
    public init(key: String) {
        self.key = key
    }

    public func startBrowsing() {
        browser?.cancel()
        let browser = NWBrowser(for: .bonjour(type: LANProtocol.serviceType, domain: nil), using: .skirmish)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            MainActor.assumeIsolated {
                self?.matches = results.compactMap {
                    guard case .service(let name, _, _, _) = $0.endpoint else { return nil }
                    return Match(name: name, endpoint: $0.endpoint)
                }.sorted { $0.name < $1.name }
            }
        }
        browser.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .ready: self?.problem = nil
                case .waiting(let error), .failed(let error): self?.problem = error.localizedDescription
                default: break
                }
            }
        }
        browser.start(queue: .main)
        self.browser = browser
    }

    public func stopBrowsing() {
        browser?.cancel()
        browser = nil
    }

    public func join(_ match: Match, as setup: PlayerSetup) {
        join(match.endpoint, as: setup)
    }

    func join(_ endpoint: NWEndpoint, as setup: PlayerSetup) {
        leave()
        joined = (endpoint, setup)
        status = .connecting
        connect()
    }

    public func leave() {
        attempt?.cancel()
        attempt = nil
        peer?.close()
        peer = nil
        joined = nil
        view = nil
        status = .browsing
    }

    public func send(_ action: PlayerAction) {
        peer?.send(GuestMessage.action(action))
    }

    /// Tries at once instead of waiting for the next attempt.
    public func resume() {
        if status == .reconnecting { connect() }
    }

    private func connect() {
        guard let joined else { return }
        peer?.close()
        let peer = Peer<HostMessage>(NWConnection(to: joined.endpoint, using: .skirmish))
        self.peer = peer
        peer.onReady = { [weak peer, key] in
            peer?.send(GuestMessage.hello(
                version: LANProtocol.version, key: key,
                name: joined.setup.name, squad: joined.setup.squad))
        }
        peer.onMessage = { [weak self, weak peer] message in
            if let self, self.peer === peer { self.receive(message) }
        }
        peer.onClose = { [weak self, weak peer] in
            if let self, self.peer === peer { self.lostConnection() }
        }
        peer.start()

        // A connection to a device that went away can hang without failing.
        attempt?.cancel()
        attempt = Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled, let self else { return }
            if self.status == .connecting || self.status == .reconnecting { self.lostConnection() }
        }
    }

    private func receive(_ message: HostMessage) {
        switch message {
        case .waiting:
            status = .waiting
        case .view(let view):
            status = .playing
            self.view = view
            onView(view)
        case .refused(let refusal):
            leave()
            status = .refused(refusal)
        }
    }

    private func lostConnection() {
        peer?.close()
        peer = nil
        attempt?.cancel()
        guard view != nil else {
            leave()
            status = .unreachable
            return
        }
        status = .reconnecting
        attempt = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { self?.connect() }
        }
    }
}
