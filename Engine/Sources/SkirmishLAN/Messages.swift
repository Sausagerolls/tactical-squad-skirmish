import Foundation
import SkirmishEngine

/// The wire format is JSON behind a four-byte big-endian length. See docs/LAN.md.
public enum LANProtocol {
    public static let version = 1
    public static let serviceType = "_skirmish._tcp"
    static let maxMessageBytes = 1 << 20
    static let maxNameLength = 24
    static let heartbeatInterval = Duration.seconds(5)
    static let silenceLimit = Duration.seconds(15)
}

/// Guest to host.
enum GuestMessage: Codable, Sendable {
    /// `key` stays the same for one device, so the host recognises a guest that comes back.
    case hello(version: Int, key: String, name: String, squad: [UnitKind])
    case action(PlayerAction)
}

/// Host to guest.
enum HostMessage: Codable, Sendable {
    /// The host has the request and has not started the match yet.
    case waiting
    case view(PlayerView)
    case refused(Refusal)
}

public enum Refusal: String, Codable, Sendable {
    case differentVersion, busy, declined, invalidSquad
}

/// Splits a byte stream into messages.
struct FrameReader {
    struct TooLong: Error {}
    private var buffer = Data()

    mutating func append(_ data: Data) throws -> [Data] {
        buffer.append(data)
        var frames: [Data] = []
        while buffer.count >= 4 {
            let length = buffer.prefix(4).reduce(0) { $0 << 8 | Int($1) }
            guard length <= LANProtocol.maxMessageBytes else { throw TooLong() }
            guard buffer.count >= 4 + length else { break }
            frames.append(Data(buffer.dropFirst(4).prefix(length)))
            buffer = Data(buffer.dropFirst(4 + length))
        }
        return frames
    }

    static func frame(_ body: Data) -> Data {
        withUnsafeBytes(of: UInt32(body.count).bigEndian) { Data($0) } + body
    }
}
