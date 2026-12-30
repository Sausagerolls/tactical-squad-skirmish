# LAN format

Version 1. An app for another platform can play against the iOS app when it
follows this format.

## Finding a match

The host announces a Bonjour (DNS-SD) service of type `_skirmish._tcp`. The
service name is the name of the host player. The guest opens a TCP connection to
that service.

## Messages

Each message is a four-byte big-endian length, followed by that many bytes of
UTF-8 JSON. The limit is 1 MiB.

A message of length 0 is a heartbeat. Each side sends one every 5 seconds, and
closes the connection when it hears nothing for 15 seconds.

Enums use the Swift `Codable` form: an object with one key, which is the case
name. Values without a label are named `_0`, `_1` and so on. Fields that are nil
are left out, except inside `tiles`, where they are `null`.

Guest to host:

```json
{"hello": {"version": 1, "key": "random-id", "name": "Sam", "squad": ["scout", "heavy"]}}
{"action": {"_0": {"move": {"unitID": 100, "path": [{"x": 8, "y": 1}]}}}}
{"action": {"_0": {"attack": {"unitID": 100, "targetID": 2}}}}
{"action": {"_0": {"interact": {"unitID": 100}}}}
{"action": {"_0": {"endTurn": {}}}}
{"action": {"_0": {"surrender": {}}}}
```

Host to guest:

```json
{"waiting": {}}
{"view": {"_0": { }}}
{"refused": {"_0": "busy"}}
```

`refused` is `differentVersion`, `busy`, `declined` or `invalidSquad`. The fields
of a view are in `Engine/Sources/SkirmishEngine/PlayerView.swift`, and
`Fixtures/matches.json` has complete examples.

## Flow

1. The guest connects and sends `hello`.
2. The host answers `waiting` until its player starts the match, or `refused` and closes.
3. The host sends a `view` when the match starts and after every change. It also sends one when it rejects an action, so each action gets an answer.
4. After a lost connection, the guest connects again and sends `hello` with the same `key`. The host sends the current view.

The guest is always the second side. Its unit ids start at 100.

The connection is not encrypted. It carries player names and moves only, plus the
key, which has no use outside the match.
