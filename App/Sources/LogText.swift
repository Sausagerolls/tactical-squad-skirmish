import SkirmishEngine
import SwiftUI

/// Turns log entries into text for one player.
struct LogLine {
    enum Tone { case neutral, good, bad }

    let text: String
    var detail: String?
    var tone = Tone.neutral

    init(_ event: GameEvent, for view: PlayerView) {
        let me = view.side
        func name(_ side: Side) -> String { side == me ? "You" : view.names[side.rawValue] }
        func unit(_ unit: UnitLabel, startsSentence: Bool = true) -> String {
            unit.side == me ? unit.name
                : "\(startsSentence ? "Enemy" : "the enemy") \(unit.kind.stats.name.lowercased())"
        }

        switch event {
        case .turnStarted(let side):
            text = side == me ? "Your turn" : "\(view.names[side.rawValue])'s turn"
        case .unitMoved(let label, let path):
            if label.side == me {
                text = "\(label.name) moved \(path.count - 1) \(path.count == 2 ? "tile" : "tiles")"
            } else {
                text = "\(unit(label)) was seen moving"
            }
        case .enemySpotted(let label):
            text = "\(unit(label)) spotted"
            tone = .good
        case .attack(let report):
            let attacker = report.attacker.map { unit($0) } ?? "A hidden enemy"
            let target = unit(report.target, startsSentence: false)
            switch report.outcome {
            case .miss: text = "\(attacker) missed \(target)"
            case .hit: text = "\(attacker) hit \(target) for \(report.damage)"
            case .crit: text = "\(attacker) hit \(target) critically for \(report.damage)"
            }
            detail = Self.math(report)
            if report.outcome != .miss { tone = report.target.side == me ? .bad : .good }
        case .unitDefeated(let label):
            text = "\(unit(label)) is out of action"
            tone = label.side == me ? .bad : .good
        case .hillHeld(let side, let turns):
            text = "\(name(side)) held the hill: \(turns) of \(Rules.hillGoal)"
            tone = side == me ? .good : .bad
        case .payloadTaken(let side):
            text = "\(name(side)) picked up the payload"
            tone = side == me ? .good : .bad
        case .payloadDropped:
            text = "The payload was dropped"
        case .deviceDamaged(let owner, let damage):
            text = owner == me
                ? "Your device was hit: \(damage) of \(Rules.sabotageGoal)"
                : "Charge placed: \(damage) of \(Rules.sabotageGoal)"
            tone = owner == me ? .bad : .good
        case .matchEnded(let result):
            text = result.winner == me ? "You won" : "\(name(result.winner)) won"
            tone = result.winner == me ? .good : .bad
        }
    }

    var color: Color {
        switch tone {
        case .neutral: .primary
        case .good: Theme.good
        case .bad: Theme.bad
        }
    }

    private static func math(_ report: AttackReport) -> String {
        let dice = report.dice.map(String.init).joined(separator: " + ")
        let extras = report.modifiers.map { " \($0.value < 0 ? "−" : "+") \(abs($0.value)) \($0.reason.label)" }
        let sum = report.dice.reduce(0, +)
        let note = sum == 12 ? "two sixes always hit" : sum == 2 ? "two ones always miss" : "needs \(report.threshold)"
        return "Rolled \(dice)\(extras.joined()) = \(report.total), \(note)"
    }
}

extension RollModifier.Reason {
    var label: String {
        switch self {
        case .lowCover: "low cover"
        case .fullCover: "full cover"
        case .highGround: "high ground"
        case .lowGround: "low ground"
        }
    }
}
