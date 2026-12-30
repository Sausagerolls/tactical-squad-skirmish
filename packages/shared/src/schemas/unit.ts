import { z } from 'zod';
import { CoordSchema, IdSchema } from './common.ts';

/** Fixed stats for a kind of unit. There is no per-unit customization in the MVP. */
export const UnitTemplateSchema = z.strictObject({
  id: IdSchema,
  name: z.string().min(1).max(40),
  description: z.string().max(280),
  pointCost: z.int().positive(),
  maxHealth: z.int().positive(),
  /** Vision radius in tiles. */
  sight: z.int().positive(),
  /** AP per movement point; each tile costs its own `moveCost` in movement points. */
  moveApCost: z.int().positive(),
  attack: z.strictObject({
    apCost: z.int().positive(),
    /** Maximum distance in tiles. */
    range: z.int().positive(),
    /** Minimum dice total that hits, before cover and elevation modifiers. */
    hitThreshold: z.int().positive(),
    damage: z.int().positive(),
    critDamage: z.int().positive(),
  }),
});
export type UnitTemplate = z.infer<typeof UnitTemplateSchema>;

export const SquadMemberSchema = z.strictObject({
  id: IdSchema,
  templateId: IdSchema,
  name: z.string().trim().min(1).max(40),
});
export type SquadMember = z.infer<typeof SquadMemberSchema>;

/** A saved squad. The point cap depends on the match, so the server checks it separately. */
export const SquadSchema = z
  .strictObject({
    id: IdSchema,
    ownerId: IdSchema,
    name: z.string().trim().min(1).max(40),
    members: z.array(SquadMemberSchema).min(1).max(12),
  })
  .refine((squad) => new Set(squad.members.map((m) => m.id)).size === squad.members.length, {
    path: ['members'],
    error: 'Squad member ids must be unique',
  });
export type Squad = z.infer<typeof SquadSchema>;

/** A unit on the board. */
export const UnitSchema = z.strictObject({
  id: IdSchema,
  ownerId: IdSchema,
  templateId: IdSchema,
  name: z.string().min(1).max(40),
  position: CoordSchema,
  /** 0 means defeated. */
  health: z.int().nonnegative(),
});
export type Unit = z.infer<typeof UnitSchema>;
