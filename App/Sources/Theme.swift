import SkirmishEngine
import SwiftUI

enum Theme {
    static let background = Color(red: 0.09, green: 0.10, blue: 0.12)
    static let panel = Color(red: 0.15, green: 0.16, blue: 0.19)
    static let accent = Color(red: 0.98, green: 0.76, blue: 0.30)
    static let good = Color(red: 0.45, green: 0.85, blue: 0.50)
    static let bad = Color(red: 0.96, green: 0.42, blue: 0.38)
}

extension Side {
    var color: Color {
        self == .first ? Color(red: 0.96, green: 0.55, blue: 0.22) : Color(red: 0.30, green: 0.68, blue: 0.95)
    }
}

extension UnitKind {
    var symbol: String {
        switch self {
        case .scout: "binoculars.fill"
        case .rifleman: "figure.stand"
        case .breacher: "hammer.fill"
        case .sniper: "scope"
        case .heavy: "shield.fill"
        }
    }
}

extension ObjectiveKind {
    var title: String {
        switch self {
        case .elimination: "Elimination"
        case .kingOfTheHill: "King of the Hill"
        case .extraction: "Extraction"
        case .sabotage: "Sabotage"
        }
    }

    var summary: String {
        switch self {
        case .elimination:
            "Defeat the whole enemy squad."
        case .kingOfTheHill:
            "End \(Rules.hillGoal) of your turns with a unit on the hill and no enemy on it."
        case .extraction:
            "Pick up the payload in the middle and carry it to your start area."
        case .sabotage:
            "Place \(Rules.sabotageGoal) charges on the enemy device, near their start area."
        }
    }

    var symbol: String {
        switch self {
        case .elimination: "xmark.shield.fill"
        case .kingOfTheHill: "flag.fill"
        case .extraction: "shippingbox.fill"
        case .sabotage: "bolt.trianglebadge.exclamationmark.fill"
        }
    }
}

struct PanelStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(12).background(Theme.panel, in: .rect(cornerRadius: 14))
    }
}

extension View {
    func panel() -> some View { modifier(PanelStyle()) }

    /// Keeps menus readable on an iPad.
    func screen() -> some View {
        frame(maxWidth: 620)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
    }
}

/// The main button of a screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(.black)
            .background(Theme.accent.opacity(isEnabled ? 1 : 0.35), in: .rect(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
