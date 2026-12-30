import SkirmishEngine
import SwiftUI

struct RulesView: View {
    private let sections: [(title: String, symbol: String, lines: [String])] = [
        ("Your turn", "bolt.fill", [
            "Your squad shares \(Rules.apPerTurn) AP each turn. The player who starts gets \(Rules.openingAP) on the first turn.",
            "One unit can use at most \(Rules.apPerUnit) AP per turn.",
            "Tap a unit, tap a light tile to see the cost, then tap it again to move.",
            "A unit stops when it spots a new enemy, and pays only for the tiles it walked.",
        ]),
        ("Sight", "eye.fill", [
            "You see an enemy only while one of your units has it in sight.",
            "Dark ground is what you remember. Enemies there are not shown.",
            "Walls, trees and high ground block sight. Units see over crates and half-height walls.",
            "If you can see a tile from yours, a unit there could see you, if its sight reaches that far.",
        ]),
        ("Attacks", "dice.fill", [
            "Any unit can spot a target, but the attacker needs its own clear line and range.",
            "An attack rolls two dice. It hits when the total reaches the number that the unit needs.",
            "Low cover takes 1 from the roll and full cover takes 2, when it is next to the target and faces the attacker.",
            "Shooting from higher ground adds 1. Shooting from lower ground takes 1.",
            "Two sixes always hit, for critical damage. Two ones always miss.",
        ]),
        ("Movement", "figure.walk", [
            "Each tile costs one step. Bushes cost two, and climbing a level costs one more.",
            "Units climb or drop one level at a time, and cannot cut the corner of a wall.",
        ]),
    ]

    var body: some View {
        List {
            ForEach(sections, id: \.title) { section in
                Section {
                    ForEach(section.lines, id: \.self) { Text($0) }
                } header: {
                    Label(section.title, systemImage: section.symbol)
                }
            }
            Section {
                ForEach(ObjectiveKind.allCases) { kind in
                    VStack(alignment: .leading, spacing: 3) {
                        Label(kind.title, systemImage: kind.symbol).font(.headline)
                        Text(kind.summary).foregroundStyle(.secondary)
                    }
                }
            } header: {
                Label("Objectives", systemImage: "flag.fill")
            }
        }
        .navigationTitle("How to play")
    }
}
