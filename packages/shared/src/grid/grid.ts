import type { Coord } from '../schemas/common.ts';
import type { GameMap, Tile } from '../schemas/tile.ts';

export type GridSize = Pick<GameMap, 'width' | 'height'>;
export type TileGrid = Pick<GameMap, 'width' | 'height' | 'tiles'>;

export function inBounds(grid: GridSize, { x, y }: Coord): boolean {
  return x >= 0 && y >= 0 && x < grid.width && y < grid.height;
}

export function tileIndex(grid: GridSize, { x, y }: Coord): number {
  return y * grid.width + x;
}

/** Throws when the coordinate is outside the grid. */
export function tileAt(grid: TileGrid, coord: Coord): Tile {
  const tile = inBounds(grid, coord) ? grid.tiles[tileIndex(grid, coord)] : undefined;
  if (!tile) throw new RangeError(`No tile at (${coord.x}, ${coord.y})`);
  return tile;
}
