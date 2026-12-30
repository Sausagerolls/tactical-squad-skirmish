import { z } from 'zod';
import { CoordSchema, PlayerSlotSchema } from './common.ts';

export const MAX_ELEVATION = 8;

export const CoverSchema = z.enum(['none', 'low', 'full']);
export type Cover = z.infer<typeof CoverSchema>;

/** Appearance only. Rules read the numeric and boolean fields of the tile. */
export const TerrainSchema = z.enum(['grass', 'dirt', 'road', 'floor', 'rubble', 'water', 'wall']);
export type Terrain = z.infer<typeof TerrainSchema>;

export const TileSchema = z.strictObject({
  terrain: TerrainSchema,
  /** Ground height in levels. One level is one storey. */
  elevation: z.int().min(0).max(MAX_ELEVATION),
  /**
   * Height in levels of whatever stands on the ground here, in steps of 0.5.
   * A waist-high wall is 0.5; a one-storey wall is 1. It blocks sight, not movement.
   */
  obstacleHeight: z.number().min(0).max(MAX_ELEVATION).multipleOf(0.5),
  /** Cover that this tile gives to units standing next to it. */
  cover: CoverSchema,
  passable: z.boolean(),
  /** Movement points needed to enter this tile. */
  moveCost: z.int().positive(),
});
export type Tile = z.infer<typeof TileSchema>;

export const GameMapSchema = z
  .strictObject({
    width: z.int().min(1).max(128),
    height: z.int().min(1).max(128),
    /** Row-major: the tile at (x, y) is `tiles[y * width + x]`. */
    tiles: z.array(TileSchema),
    spawns: z.array(z.strictObject({ slot: PlayerSlotSchema, tiles: z.array(CoordSchema).min(1) })),
  })
  .superRefine((map, ctx) => {
    if (map.tiles.length !== map.width * map.height) {
      ctx.addIssue({ code: 'custom', path: ['tiles'], message: 'Expected width * height tiles' });
    }
    map.spawns.forEach((spawn, i) => {
      if (spawn.tiles.some((c) => c.x >= map.width || c.y >= map.height)) {
        ctx.addIssue({ code: 'custom', path: ['spawns', i], message: 'Spawn is outside the map' });
      }
    });
  });
export type GameMap = z.infer<typeof GameMapSchema>;
