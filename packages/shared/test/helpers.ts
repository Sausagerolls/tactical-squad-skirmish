import type { Coord, Tile, TileGrid } from '../src/index.ts';

const open: Tile = {
  terrain: 'grass',
  elevation: 0,
  obstacleHeight: 0,
  cover: 'none',
  passable: true,
  moveCost: 1,
};

const wall = (obstacleHeight: number): Tile => ({
  ...open,
  terrain: 'wall',
  obstacleHeight,
  cover: obstacleHeight < 1 ? 'low' : 'full',
  passable: false,
});

/**
 * Builds a grid from text. "." is open ground, "1" to "8" is ground at that
 * elevation, "-" is a half-height wall, "#" a one-storey wall and "T" a
 * three-storey wall. Letters a to e are open ground that `at` can look up.
 */
export function board(...rows: string[]): { grid: TileGrid; at: (letter: string) => Coord } {
  const toTile = (symbol: string): Tile => {
    if (/[1-8]/.test(symbol)) return { ...open, elevation: Number(symbol) };
    if (symbol === '-') return wall(0.5);
    if (symbol === '#') return wall(1);
    if (symbol === 'T') return wall(3);
    return open;
  };
  const grid: TileGrid = {
    width: rows[0]!.length,
    height: rows.length,
    tiles: rows.flatMap((row) => [...row].map(toTile)),
  };
  const at = (letter: string): Coord => {
    const y = rows.findIndex((row) => row.includes(letter));
    if (y < 0) throw new Error(`No "${letter}" on the board`);
    return { x: rows[y]!.indexOf(letter), y };
  };
  return { grid, at };
}
