import { describe, expect, it } from 'vitest';
import {
  canSee,
  castLineOfSight,
  hasLineOfSight,
  visibleTiles,
  type Coord,
  type TileGrid,
} from '../src/index.ts';
import { board } from './helpers.ts';

const sees = (...rows: string[]) => {
  const { grid, at } = board(...rows);
  return hasLineOfSight(grid, at('a'), at('b'));
};

describe('buildings', () => {
  it('sees across open ground', () => {
    expect(sees('a....b')).toBe(true);
  });

  it('is blocked by a wall, and names the wall', () => {
    const { grid, at } = board('a..#.b');
    expect(castLineOfSight(grid, at('a'), at('b'))).toEqual({
      visible: false,
      blockedBy: [{ x: 3, y: 0 }],
    });
  });

  it('is blocked by a building off the straight axis', () => {
    expect(sees('a.....', '..##..', '..##..', '.....b')).toBe(false);
  });

  it('sees over a half-height wall', () => {
    expect(sees('a..-.b')).toBe(true);
  });

  it('sees through a doorway but not through the wall beside it', () => {
    const { grid, at } = board('..#..', 'a...b', '..#..', '..#.c');
    expect(hasLineOfSight(grid, at('a'), at('b'))).toBe(true);
    expect(hasLineOfSight(grid, at('a'), at('c'))).toBe(false);
  });

  it('sees the wall itself but nothing behind it', () => {
    const { grid, at } = board('a.#..');
    expect(visibleTiles(grid, at('a'), 10).map((c) => c.x)).toEqual([0, 1, 2]);
  });
});

describe('corners', () => {
  it('looks past a single corner', () => {
    expect(sees('a#', '.b')).toBe(true);
  });

  it('does not look between walls that touch diagonally', () => {
    expect(sees('a#', '#b')).toBe(false);
  });
});

describe('elevation', () => {
  // Places the two viewers on tiles of any height, which letters cannot express.
  const seesAlong = (row: string) => {
    const { grid } = board(row);
    return hasLineOfSight(grid, { x: 0, y: 0 }, { x: row.length - 1, y: 0 });
  };

  it('is blocked by a hill between two units on low ground', () => {
    expect(seesAlong('..1..')).toBe(false);
  });

  it('sees over low ground between two hills', () => {
    expect(seesAlong('1...1')).toBe(true);
  });

  it('sees over a one-storey wall from high ground', () => {
    expect(seesAlong('..#...')).toBe(false);
    expect(seesAlong('2.#...')).toBe(true);
  });

  it('is still blocked by a tall building from high ground', () => {
    expect(seesAlong('2.T...')).toBe(false);
  });

  it('hides a unit close behind a wall, but not one farther back', () => {
    expect(seesAlong('2...#.')).toBe(false);
    expect(seesAlong('2...#.....')).toBe(true);
  });

  it('hides the foot of a cliff from a unit standing back from the edge', () => {
    expect(seesAlong('222.')).toBe(false);
    expect(seesAlong('2...')).toBe(true);
  });

  it('counts an obstacle from the ground that it stands on', () => {
    const { grid } = board('1.-.1');
    const raised: TileGrid = {
      ...grid,
      tiles: grid.tiles.map((t) => (t.obstacleHeight ? { ...t, elevation: 2 } : t)),
    };
    expect(hasLineOfSight(grid, { x: 0, y: 0 }, { x: 4, y: 0 })).toBe(true);
    expect(hasLineOfSight(raised, { x: 0, y: 0 }, { x: 4, y: 0 })).toBe(false);
  });
});

describe('sight range', () => {
  it('needs both range and a clear line', () => {
    const { grid, at } = board('a...b');
    expect(canSee(grid, at('a'), at('b'), 4)).toBe(true);
    expect(canSee(grid, at('a'), at('b'), 3)).toBe(false);
  });

  it('lists the same tiles that canSee accepts', () => {
    const { grid, at } = board('.....', '.a#1.', '..-..', '.T..3');
    const listed = visibleTiles(grid, at('a'), 2);
    const accepted = allCoords(grid).filter((c) => canSee(grid, at('a'), c, 2));
    expect(listed).toEqual(accepted);
  });
});

describe('symmetry', () => {
  it('gives the same answer both ways for every pair on rough terrain', () => {
    const { grid } = board(
      '..1#..2.',
      '.-..T.3.',
      '1..#...-',
      '.2..1#..',
      '#..-..4.',
      '..T..1..',
      '.1..#..2',
    );
    const coords = allCoords(grid);
    let blocked = 0;
    for (const a of coords) {
      for (const b of coords) {
        const forward = hasLineOfSight(grid, a, b);
        expect(hasLineOfSight(grid, b, a), `${JSON.stringify([a, b])}`).toBe(forward);
        if (!forward) blocked += 1;
      }
    }
    // Guards against a board on which the comparison proves nothing.
    expect(blocked).toBeGreaterThan(0);
    expect(blocked).toBeLessThan(coords.length ** 2);
  });
});

function allCoords(grid: TileGrid): Coord[] {
  return grid.tiles.map((_, i) => ({ x: i % grid.width, y: Math.floor(i / grid.width) }));
}
