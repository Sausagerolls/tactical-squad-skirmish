import Foundation
import Network

/// One connection that receives messages of a single type.
@MainActor
final class Peer<Incoming: Decodable & Sendable> {
    var onReady: () -> Void = {}
    var onMessage: (Incoming) -> Void = { _ in }
    /// Called once, when the connection fails or the other side closes it.
    var onClose: () -> Void = {}

    private let connection: NWConnection
    private var reader = FrameReader()
    private var isClosed = false

    init(_ connection: NWConnection) {
        self.connection = connection
    }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .ready: self?.onReady()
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
        connection.send(content: nil, isComplete: true, completion: .contentProcessed { [connection] _ in
            connection.cancel()
        })
    }

    private func closed() {
        guard !isClosed else { return }
        isClosed = true
        connection.cancel()
        onClose()
    }

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed else { return }
                do {
                    for frame in try self.reader.append(data ?? Data()) {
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
        // Notices within about 20 seconds when the other device disappears.
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 8
        tcp.keepaliveInterval = 4
        tcp.keepaliveCount = 3
        let parameters = NWParameters(tls: nil, tcp: tcp)
        parameters.includePeerToPeer = true
        parameters.prohibitedInterfaceTypes = [.cellular]
        return parameters
    }
}
