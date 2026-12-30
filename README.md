# Tactical Squad Skirmish

A turn-based tactics game for two players. Each player leads a small squad on a
map with buildings, high ground and fog of war, and sees only what the squad sees.

The app is self-contained. There is no server, no account, no advertising and no
tracking, and nobody has to host anything.

- **Pass and play:** two players share one device. The screen is covered while the device changes hands.
- **LAN play:** two devices on the same network find each other. One of them hosts the match.

## Status

The iPhone and iPad app has both ways to play and all four objectives. An Android
version is next.

## How it plays

- **Squads:** pick up to five units from five kinds, within a cap of 100 points.
- **Shared AP:** the whole squad spends from one pool of 10 AP per turn, and one unit can use at most 4.
- **Dice:** attacks roll two dice against a number. Cover and height change the roll. The app shows the odds before you fire and the full calculation afterwards.
- **Fog of war:** ground that you have seen stays on the map. Enemies show only while a unit has them in sight.
- **Maps:** every map is generated from hand-made pieces. Both halves are identical, so neither side starts with better ground.
- **Objectives:** Elimination, King of the Hill, Extraction and Sabotage.

The full rules are in the app under **How to play**.

## Build the iOS app

You need Xcode 16 or later. The app runs on iOS 18 and later.

1. Open `TacticalSquadSkirmish.xcodeproj`.
2. Select the app target, open **Signing & Capabilities**, and choose your team.
3. Select your device and run.

The project file is generated from `project.yml`. After you add or remove files,
run [`xcodegen generate`](https://github.com/yonaskolb/XcodeGen).

Run the rules and network tests without a device:

```bash
cd Engine
swift test
```

## Code

| Folder | Contents |
| --- | --- |
| `Engine/Sources/SkirmishEngine` | All rules, with no user interface or network code |
| `Engine/Sources/SkirmishLAN` | Finding, hosting and joining a match on the local network |
| `App/Sources` | The SwiftUI app |
| `docs/DESIGN.md` | How the parts fit together, and the rules in detail |
| `docs/LAN.md` | The network format, for other clients |

## Privacy

The app stores the match in progress, player names and squads on the device. In a
LAN match, the two devices exchange player names, squads, moves and a random key
that lets a player come back after losing the connection. Nothing else is
collected or sent.
