import Foundation
import Network

/// One connection that receives messages of a single type. Both sides send an
/// empty message every few seconds, so each notices when the other disappears.
@MainActor
final class Peer<Incoming: Decodable & Sendable> {
    var onReady: () -> Void = {}
    var onMessage: (Incoming) -> Void = { _ in }
    /// Called once, when the connection fails or the other side closes it.
    var onClose: () -> Void = {}

    private let connection: NWConnection
    private var reader = FrameReader()
    private var isClosed = false
    private var lastHeard = ContinuousClock.now
    private var heartbeat: Task<Void, Never>?

    init(_ connection: NWConnection) {
        self.connection = connection
    }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .ready:
                    self?.onReady()
                    self?.startHeartbeat()
                case .failed, .cancelled: self?.closed()
                default: break
                }
            }
        }
        connection.start(queue: .main)
        receive()
    }

    func send(_ message: some Encodable) {
        guard !isClosed, let body = try? JSONEncoder().encode(message) else { return }
        connection.send(content: FrameReader.frame(body), completion: .contentProcessed { _ in })
    }

    /// Closes without calling `onClose`. Messages already sent still arrive.
    func close() {
        isClosed = true
        heartbeat?.cancel()
        connection.send(content: nil, isComplete: true, completion: .contentProcessed { [connection] _ in
            connection.cancel()
        })
    }

    private func closed() {
        guard !isClosed else { return }
        isClosed = true
        heartbeat?.cancel()
        connection.cancel()
        onClose()
    }

    private func startHeartbeat() {
        lastHeard = .now
        heartbeat = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if .now - self.lastHeard > LANProtocol.silenceLimit { return self.closed() }
                self.connection.send(content: FrameReader.frame(Data()), completion: .contentProcessed { _ in })
                try? await Task.sleep(for: LANProtocol.heartbeatInterval)
            }
        }
    }

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed else { return }
                if data != nil { self.lastHeard = .now }
                do {
                    for frame in try self.reader.append(data ?? Data()) where !frame.isEmpty {
                        self.onMessage(try JSONDecoder().decode(Incoming.self, from: frame))
                        if self.isClosed { return }
                    }
                } catch {
                    return self.closed()
                }
                if isComplete || error != nil { self.closed() } else { self.receive() }
            }
        }
    }
}

extension NWParameters {
    /// Local connections only. Peer-to-peer lets two Apple devices play without a router.
    static var skirmish: NWParameters {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        let parameters = NWParameters(tls: nil, tcp: tcp)
        parameters.includePeerToPeer = true
        parameters.prohibitedInterfaceTypes = [.cellular]
        return parameters
    }
}
