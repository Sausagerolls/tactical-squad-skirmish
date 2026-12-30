import { z } from 'zod';
import { CoordSchema, IdSchema } from './common.ts';
import { UnitSchema } from './unit.ts';

/** Everything needed to show the player why an attack hit or missed. */
export const AttackRollSchema = z.strictObject({
  dice: z.array(z.int().min(1).max(6)).min(1),
  modifiers: z.array(
    z.strictObject({
      reason: z.enum(['low_cover', 'full_cover', 'high_ground', 'low_ground']),
      /** Added to the dice total. */
      value: z.int(),
    }),
  ),
  total: z.int(),
  threshold: z.int(),
});
export type AttackRoll = z.infer<typeof AttackRollSchema>;

export const MatchEndReasonSchema = z.enum(['elimination', 'objective', 'surrender', 'timeout']);
export type MatchEndReason = z.infer<typeof MatchEndReasonSchema>;

/** Events are filtered per player, like state, before they leave the server. */
export const GameEventSchema = z.discriminatedUnion('type', [
  z.strictObject({ type: z.literal('TURN_STARTED'), playerId: IdSchema, turn: z.int().positive() }),
  z.strictObject({
    type: z.literal('UNIT_MOVED'),
    unitId: IdSchema,
    /** Start tile first. An opponent receives only the part they could see. */
    path: z.array(CoordSchema).min(1),
  }),
  z.strictObject({ type: z.literal('UNIT_SPOTTED'), unit: UnitSchema }),
  z.strictObject({ type: z.literal('UNIT_HIDDEN'), unitId: IdSchema }),
  z.strictObject({
    type: z.literal('ATTACK_RESOLVED'),
    /** Null when the receiving player cannot see the attacker. */
    attackerId: IdSchema.nullable(),
    targetId: IdSchema,
    roll: AttackRollSchema,
    outcome: z.enum(['miss', 'hit', 'crit']),
    damage: z.int().nonnegative(),
  }),
  z.strictObject({ type: z.literal('UNIT_DEFEATED'), unitId: IdSchema }),
  z.strictObject({
    type: z.literal('OBJECTIVE_UPDATED'),
    playerId: IdSchema,
    change: z.enum(['hill_held', 'payload_taken', 'payload_dropped', 'target_sabotaged']),
  }),
  z.strictObject({
    type: z.literal('MATCH_ENDED'),
    winnerId: IdSchema.nullable(),
    reason: MatchEndReasonSchema,
  }),
]);
export type GameEvent = z.infer<typeof GameEventSchema>;
