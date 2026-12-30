import type { Coord } from '../schemas/common.ts';
import { chebyshevDistance } from './distance.ts';
import { inBounds, tileAt, type TileGrid } from './grid.ts';
import { supercoverLine } from './line.ts';

/** Height of a unit's eyes above the ground it stands on, in levels. */
export const EYE_HEIGHT = 0.75;

// Elevation is whole levels, obstacles are half levels and eyes are at 0.75, so
// counting in quarter levels keeps every height an integer.
const QUARTERS = 4;

export interface LineOfSight {
  visible: boolean;
  /** The first tiles that block the line: one tile, two at a corner, or none. */
  blockedBy: Coord[];
}

/**
 * Casts a sightline from eye to eye between units standing on two tiles.
 *
 * - A tile between them blocks when its ground plus obstacle rises above the line.
 * - The two end tiles never block, so a unit sees over the edge it stands on and
 *   a wall tile can itself be seen.
 * - When the line passes exactly through a corner, both tiles beside the corner
 *   must block. Units can look past one corner, but not between two walls that
 *   touch diagonally.
 * - The result is symmetric: if A sees B, then B sees A.
 * - Units do not block sight.
 */
export function castLineOfSight(grid: TileGrid, from: Coord, to: Coord): LineOfSight {
  const fromEye = (tileAt(grid, from).elevation + EYE_HEIGHT) * QUARTERS;
  const toEye = (tileAt(grid, to).elevation + EYE_HEIGHT) * QUARTERS;
  const { length, steps } = supercoverLine(from, to);

  for (const step of steps.slice(1, -1)) {
    // The line is straight, so its lowest point over a tile is at one end of the stretch.
    const lowest = toEye < fromEye ? step.exit : step.enter;
    const lineHeight = fromEye * length + (toEye - fromEye) * lowest;
    const blocks = (coord: Coord) => {
      const tile = tileAt(grid, coord);
      return (tile.elevation + tile.obstacleHeight) * QUARTERS * length > lineHeight;
    };
    const tiles = step.kind === 'tile' ? [step.tile] : step.sides;
    if (tiles.every(blocks)) return { visible: false, blockedBy: tiles };
  }
  return { visible: true, blockedBy: [] };
}

export function hasLineOfSight(grid: TileGrid, from: Coord, to: Coord): boolean {
  return castLineOfSight(grid, from, to).visible;
}

/** Tiles that a unit on `from` sees, within `sight` tiles, in row-major order. */
export function visibleTiles(grid: TileGrid, from: Coord, sight: number): Coord[] {
  const visible: Coord[] = [];
  for (let y = from.y - sight; y <= from.y + sight; y += 1) {
    for (let x = from.x - sight; x <= from.x + sight; x += 1) {
      const to = { x, y };
      if (inBounds(grid, to) && hasLineOfSight(grid, from, to)) visible.push(to);
    }
  }
  return visible;
}

/** Whether a unit on `from` with this `sight` stat sees `to`. */
export function canSee(grid: TileGrid, from: Coord, to: Coord, sight: number): boolean {
  return chebyshevDistance(from, to) <= sight && hasLineOfSight(grid, from, to);
}
