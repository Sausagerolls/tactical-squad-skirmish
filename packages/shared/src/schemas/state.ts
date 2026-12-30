import { z } from 'zod';
import { IdSchema, PlayerSlotSchema } from './common.ts';
import { MatchEndReasonSchema } from './event.ts';
import { ObjectiveSchema } from './objective.ts';
import { GameMapSchema, TileSchema } from './tile.ts';
import { UnitSchema } from './unit.ts';

export const MatchRulesSchema = z.strictObject({
  mode: z.enum(['live', 'async']),
  squadPointCap: z.int().positive(),
  /** Size of the AP pool that the whole squad shares each turn. */
  apPerTurn: z.int().positive(),
  turnTimerSeconds: z.int().positive().nullable(),
});
export type MatchRules = z.infer<typeof MatchRulesSchema>;

export const MatchResultSchema = z.strictObject({
  winnerId: IdSchema.nullable(),
  reason: MatchEndReasonSchema,
});
export type MatchResult = z.infer<typeof MatchResultSchema>;

export const PlayerStateSchema = z.strictObject({
  id: IdSchema,
  slot: PlayerSlotSchema,
  /** AP left in the shared pool this turn. */
  ap: z.int().nonnegative(),
  /** Indexes into `map.tiles` that this player has seen at least once. */
  exploredTiles: z.array(z.int().nonnegative()),
});
export type PlayerState = z.infer<typeof PlayerStateSchema>;

/**
 * The full truth about a match. SERVER ONLY: never send this to a client.
 * Clients receive a `PlayerView`.
 */
export const GameStateSchema = z.strictObject({
  matchId: IdSchema,
  /** Goes up by one with each accepted action. */
  version: z.int().nonnegative(),
  rules: MatchRulesSchema,
  map: GameMapSchema,
  players: z.tuple([PlayerStateSchema, PlayerStateSchema]),
  units: z.array(UnitSchema),
  objective: ObjectiveSchema,
  turn: z.int().positive(),
  activePlayerId: IdSchema,
  /** Dice generator state. Anyone who has it can predict every later roll. */
  rngState: z.int().nonnegative(),
  result: MatchResultSchema.nullable(),
});
export type GameState = z.infer<typeof GameStateSchema>;

/**
 * What one player is allowed to know. The shape differs from `GameState` on
 * purpose, so that passing a raw state where a view is expected fails both the
 * type check and strict parsing.
 */
export const PlayerViewSchema = z.strictObject({
  matchId: IdSchema,
  version: z.int().nonnegative(),
  rules: MatchRulesSchema,
  you: z.strictObject({ id: IdSchema, slot: PlayerSlotSchema, ap: z.int().nonnegative() }),
  opponentId: IdSchema,
  map: z.strictObject({
    width: z.int().positive(),
    height: z.int().positive(),
    /** Row-major. Null means not explored yet. */
    tiles: z.array(TileSchema.nullable()),
    /** Indexes of tiles in sight now. Explored tiles that are not listed are drawn dimmed. */
    visibleTiles: z.array(z.int().nonnegative()),
  }),
  ownUnits: z.array(UnitSchema),
  /** Only the enemies in line of sight now. */
  visibleEnemies: z.array(UnitSchema),
  objective: ObjectiveSchema,
  turn: z.int().positive(),
  activePlayerId: IdSchema,
  result: MatchResultSchema.nullable(),
});
export type PlayerView = z.infer<typeof PlayerViewSchema>;
