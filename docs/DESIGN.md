# Design

## Principles

1. **No running costs.** No server, relay, account or paid service. Nobody hosts anything.
2. **One set of rules.** Every rule lives in `SkirmishEngine`. Apps show state and send actions.
3. **Screens never hold secrets.** `GameState` is the full truth. A screen or a guest device only gets a `PlayerView`, which leaves out hidden enemies, unexplored ground and the dice generator.
4. **Same path for every mode.** Pass and play, host and guest all turn a tap into a `PlayerAction` and draw the `PlayerView` that comes back.

`GameState.apply(action, by: side)` checks an action, applies it, and throws
without changing anything when the action is not allowed. The dice generator is
part of the saved state, so closing the app cannot change a roll.

In a LAN match, the host device holds the `GameState`. A modified host app could
therefore read it. That is the cost of having no server.

## Rules in detail

**Board.** 17 by 23 square tiles. The lower half is generated and turned by 180
degrees to make the upper half. A map is used only if a unit can walk from the
start area to the other start area and to the objective.

**Height.** Ground height is in whole levels, and obstacles are in half levels.
Units look from 0.75 levels above their ground, so they see over a half-height
wall and not over a full one.

**Line of sight.** Goes from eye to eye.

- It is symmetric: if A sees B, B sees A, as long as both have the sight range.
- Units look past one corner, but not between two walls that touch diagonally.
- Units do not block sight.
- All calculations use integers, so every platform gets the same answer.

**Distance.** A diagonal step counts as one tile.

**Movement.** A step costs the move cost of the tile, plus one when it climbs a
level. A step changes height by at most one level. A diagonal step needs both
tiles beside it to be free. Units pass friends but not enemies. AP is rounded up
for each move. A move goes only over explored ground, and stops early when the
unit spots a new enemy.

**Attacks.** Any unit may spot the target. The attacker needs range and its own
line of sight.

| Modifier | Roll |
| --- | --- |
| Low cover | −1 |
| Full cover | −2 |
| Attacker is higher | +1 |
| Attacker is lower | −1 |

Cover counts when it is next to the target, on a side that faces the attacker. A
total at or above the threshold of the unit hits. Two sixes are always a critical
hit. Two ones always miss.

**First turn.** The player who starts gets 6 AP on the first turn instead of 10.

**Objectives.** Defeating the enemy squad wins in every mode.

- *King of the Hill:* a turn counts when it ends with a unit of that player on the hill and no enemy there. Three turns win. They do not have to be in a row.
- *Extraction:* picking up the payload costs 2 AP. The payload drops when its carrier is defeated. Both players always see where it is.
- *Sabotage:* each charge on the enemy device costs 2 AP. Three charges win.
