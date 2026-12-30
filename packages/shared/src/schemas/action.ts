import { z } from 'zod';
import { CoordSchema, IdSchema } from './common.ts';

/** What a client may ask for. The server decides everything else, including the dice. */
export const PlayerActionSchema = z.discriminatedUnion('type', [
  z.strictObject({
    type: z.literal('MOVE_UNIT'),
    unitId: IdSchema,
    /** Each tile entered, in order, without the start tile. */
    path: z.array(CoordSchema).min(1).max(64),
  }),
  z.strictObject({
    type: z.literal('ATTACK'),
    unitId: IdSchema,
    targetUnitId: IdSchema,
  }),
  z.strictObject({
    type: z.literal('INTERACT'),
    unitId: IdSchema,
    target: CoordSchema,
  }),
  z.strictObject({ type: z.literal('END_TURN') }),
]);
export type PlayerAction = z.infer<typeof PlayerActionSchema>;

/** `expectedVersion` stops a retried or stale request from being applied twice. */
export const ActionRequestSchema = z.strictObject({
  expectedVersion: z.int().nonnegative(),
  action: PlayerActionSchema,
});
export type ActionRequest = z.infer<typeof ActionRequestSchema>;
