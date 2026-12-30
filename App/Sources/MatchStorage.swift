import Foundation
import SkirmishEngine
import SkirmishLAN

/// Keeps the match in progress, and what the players last picked, on this device.
@MainActor
enum MatchStorage {
    struct SavedMatch: Codable {
        let game: GameState
        /// Set when this device hosts a LAN match.
        let guest: LANHost.Guest?
    }

    private static let file = URL.applicationSupportDirectory.appending(path: "match.json")

    static func save(_ match: SavedMatch) {
        try? FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(match).write(to: file, options: .atomic)
    }

    static func load() -> SavedMatch? {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(SavedMatch.self, from: $0) }
    }

    static func clear() {
        try? FileManager.default.removeItem(at: file)
    }

    /// Names and squads by seat, as last used.
    static func setup(for side: Side) -> PlayerSetup {
        if let data = UserDefaults.standard.data(forKey: "setup\(side.rawValue)"),
           let setup = try? JSONDecoder().decode(PlayerSetup.self, from: data),
           setup.squad.isEmpty || Rules.isValidSquad(setup.squad) {
            return setup
        }
        return PlayerSetup(name: "Player \(side.rawValue + 1)", squad: [.scout, .rifleman, .breacher, .rifleman])
    }

    static func save(_ setup: PlayerSetup, for side: Side) {
        UserDefaults.standard.set(try? JSONEncoder().encode(setup), forKey: "setup\(side.rawValue)")
    }

    /// Lets a host recognise this device when it comes back. Random, and used for nothing else.
    static var deviceKey: String {
        if let key = UserDefaults.standard.string(forKey: "deviceKey") { return key }
        let key = UUID().uuidString
        UserDefaults.standard.set(key, forKey: "deviceKey")
        return key
    }
}
