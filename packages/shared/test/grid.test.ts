import { describe, expect, it } from 'vitest';
import { chebyshevDistance, manhattanDistance, supercoverLine, tileAt } from '../src/index.ts';
import { board } from './helpers.ts';

const tilesOn = (from: [number, number], to: [number, number]) =>
  supercoverLine({ x: from[0], y: from[1] }, { x: to[0], y: to[1] }).steps.map((s) =>
    s.kind === 'tile' ? [s.tile.x, s.tile.y] : 'corner',
  );

describe('distance', () => {
  it('counts diagonal steps as two (Manhattan) or one (Chebyshev)', () => {
    expect(manhattanDistance({ x: 1, y: 1 }, { x: 4, y: 3 })).toBe(5);
    expect(chebyshevDistance({ x: 1, y: 1 }, { x: 4, y: 3 })).toBe(3);
  });
});

describe('tileAt', () => {
  it('rejects a column past the edge instead of wrapping to the next row', () => {
    const { grid } = board('..', '..');
    expect(() => tileAt(grid, { x: 2, y: 0 })).toThrow(RangeError);
  });
});

describe('supercoverLine', () => {
  it('returns the single tile when both ends are equal', () => {
    expect(tilesOn([2, 2], [2, 2])).toEqual([[2, 2]]);
  });

  it('walks straight lines in both directions', () => {
    expect(tilesOn([0, 0], [3, 0])).toEqual([[0, 0], [1, 0], [2, 0], [3, 0]]);
    expect(tilesOn([1, 2], [1, 0])).toEqual([[1, 2], [1, 1], [1, 0]]);
  });

  it('reports corners on an exact diagonal', () => {
    expect(tilesOn([0, 0], [2, 2])).toEqual([[0, 0], 'corner', [1, 1], 'corner', [2, 2]]);
  });

  it('includes every tile that a shallow line crosses', () => {
    expect(tilesOn([0, 0], [3, 1])).toEqual([[0, 0], [1, 0], 'corner', [2, 1], [3, 1]]);
    expect(tilesOn([0, 0], [4, 1])).toEqual([[0, 0], [1, 0], [2, 0], [2, 1], [3, 1], [4, 1]]);
  });

  it('covers the whole length without gaps', () => {
    const { length, steps } = supercoverLine({ x: 0, y: 7 }, { x: 5, y: 0 });
    expect(steps[0]!.enter).toBe(0);
    expect(steps.at(-1)!.exit).toBe(length);
    steps.slice(1).forEach((step, i) => expect(step.enter).toBe(steps[i]!.exit));
  });
});
