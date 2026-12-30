import { z } from 'zod';
import { CoordSchema, IdSchema } from './common.ts';
import { TileSchema } from './tile.ts';

/** In `rows`, a space leaves the terrain under the prefab unchanged. */
export const PREFAB_TRANSPARENT = ' ';

/**
 * A hand-made map piece, written as text rows plus a legend:
 *
 *   rows:   ["###", "#.#", "# #"]
 *   legend: { "#": { terrain: "wall", ... }, ".": { terrain: "floor", ... } }
 *
 * Legend elevations are relative to the ground where the prefab is stamped.
 */
export const MapPrefabSchema = z
  .strictObject({
    id: IdSchema,
    name: z.string().min(1).max(60),
    rows: z.array(z.string().min(1).max(32)).min(1).max(32),
    legend: z.record(z.string().length(1), TileSchema),
    markers: z.array(CoordSchema.extend({ kind: z.enum(['spawn', 'objective']) })),
  })
  .superRefine((prefab, ctx) => {
    const width = prefab.rows[0]?.length ?? 0;
    if (PREFAB_TRANSPARENT in prefab.legend) {
      ctx.addIssue({ code: 'custom', path: ['legend'], message: 'Space is reserved' });
    }
    prefab.rows.forEach((row, y) => {
      if (row.length !== width) {
        ctx.addIssue({ code: 'custom', path: ['rows', y], message: 'Rows must have equal length' });
      }
      for (const symbol of new Set(row)) {
        if (symbol !== PREFAB_TRANSPARENT && !Object.hasOwn(prefab.legend, symbol)) {
          ctx.addIssue({
            code: 'custom',
            path: ['rows', y],
            message: `Symbol "${symbol}" is not in the legend`,
          });
        }
      }
    });
    prefab.markers.forEach((marker, i) => {
      if (marker.x >= width || marker.y >= prefab.rows.length) {
        ctx.addIssue({ code: 'custom', path: ['markers', i], message: 'Marker is outside the prefab' });
      }
    });
  });
export type MapPrefab = z.infer<typeof MapPrefabSchema>;
