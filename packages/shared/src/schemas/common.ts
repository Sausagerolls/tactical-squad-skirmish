import { z } from 'zod';

export const IdSchema = z.string().min(1).max(64);

export const CoordSchema = z.strictObject({
  x: z.int().nonnegative(),
  y: z.int().nonnegative(),
});
export type Coord = z.infer<typeof CoordSchema>;

/** Matches have two sides. Slot 0 takes the first turn. */
export const PlayerSlotSchema = z.union([z.literal(0), z.literal(1)]);
export type PlayerSlot = z.infer<typeof PlayerSlotSchema>;
