import { z } from 'zod';
import { CoordSchema, IdSchema } from './common.ts';

/**
 * Objective definition and progress together. Eliminating the enemy squad
 * wins in every mode; the other modes add a second way to win.
 */
export const ObjectiveSchema = z.discriminatedUnion('type', [
  z.strictObject({ type: z.literal('elimination') }),
  z.strictObject({
    type: z.literal('king_of_the_hill'),
    zone: z.array(CoordSchema).min(1),
    turnsToHold: z.int().positive(),
    /** Turns held so far, by player id. */
    turnsHeld: z.record(IdSchema, z.int().nonnegative()),
  }),
  z.strictObject({
    type: z.literal('extraction'),
    /** Where the payload lies when nobody carries it. */
    payloadPosition: CoordSchema,
    carrierUnitId: IdSchema.nullable(),
    exits: z.array(z.strictObject({ playerId: IdSchema, tiles: z.array(CoordSchema).min(1) })),
  }),
  z.strictObject({
    type: z.literal('sabotage'),
    attackerId: IdSchema,
    targets: z
      .array(z.strictObject({ id: IdSchema, position: CoordSchema, sabotaged: z.boolean() }))
      .min(1),
  }),
]);
export type Objective = z.infer<typeof ObjectiveSchema>;
export type ObjectiveType = Objective['type'];
