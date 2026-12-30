public enum ObjectiveKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case elimination, kingOfTheHill, extraction, sabotage

    public var id: String { rawValue }
}

/// The objective and its progress. Both players see all of it.
/// Defeating the whole enemy squad wins in every mode.
public enum Objective: Codable, Sendable, Equatable {
    case elimination
    case kingOfTheHill(Hill)
    case extraction(Payload)
    case sabotage(Sabotage)

    public struct Hill: Codable, Sendable, Equatable {
        public let zone: [Coord]
        /// Turns held so far, by `Side.rawValue`.
        public internal(set) var held = [0, 0]
    }

    public struct Payload: Codable, Sendable, Equatable {
        /// Follows the carrier. The payload has a tracker, so both players know where it is.
        public internal(set) var position: Coord
        public internal(set) var carrierID: Int?
    }

    public struct Sabotage: Codable, Sendable, Equatable {
        /// By `Side.rawValue` of the owner. Each side attacks the device of the other.
        public let devices: [Coord]
        public internal(set) var damage = [0, 0]
    }

    public var kind: ObjectiveKind {
        switch self {
        case .elimination: .elimination
        case .kingOfTheHill: .kingOfTheHill
        case .extraction: .extraction
        case .sabotage: .sabotage
        }
    }
}
