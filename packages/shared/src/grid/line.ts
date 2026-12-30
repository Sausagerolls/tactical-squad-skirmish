import type { Coord } from '../schemas/common.ts';

/**
 * One stretch of a line between two tile centres. `enter / length` and
 * `exit / length` are the fractions of the line where the stretch starts and
 * ends. They are integers, so comparisons are exact in both directions.
 */
export type LineStep =
  /** The line crosses the inside of `tile`. */
  | { kind: 'tile'; tile: Coord; enter: number; exit: number }
  /** The line passes exactly through the corner shared by the `sides` tiles. */
  | { kind: 'corner'; sides: [Coord, Coord]; enter: number; exit: number };

export interface SupercoverLine {
  length: number;
  steps: LineStep[];
}

/** Every tile that the straight line from `from` to `to` touches, both ends included. */
export function supercoverLine(from: Coord, to: Coord): SupercoverLine {
  const dx = Math.abs(to.x - from.x);
  const dy = Math.abs(to.y - from.y);
  const signX = Math.sign(to.x - from.x);
  const signY = Math.sign(to.y - from.y);

  // The line leaves column i at fraction (2i + 1) / 2dx, and row j at (2j + 1) / 2dy.
  // Multiplying by `length` turns both into integers on the same scale.
  const length = 2 * Math.max(dx, 1) * Math.max(dy, 1);
  const leaveColumn = (i: number) => (dx === 0 ? Infinity : (2 * i + 1) * Math.max(dy, 1));
  const leaveRow = (j: number) => (dy === 0 ? Infinity : (2 * j + 1) * Math.max(dx, 1));
  const at = (i: number, j: number): Coord => ({ x: from.x + signX * i, y: from.y + signY * j });

  const steps: LineStep[] = [];
  let i = 0;
  let j = 0;
  let enter = 0;
  while (i < dx || j < dy) {
    const column = leaveColumn(i);
    const row = leaveRow(j);
    const exit = Math.min(column, row);
    steps.push({ kind: 'tile', tile: at(i, j), enter, exit });
    if (column === row) {
      steps.push({ kind: 'corner', sides: [at(i + 1, j), at(i, j + 1)], enter: exit, exit });
    }
    if (column <= row) i += 1;
    if (row <= column) j += 1;
    enter = exit;
  }
  steps.push({ kind: 'tile', tile: at(i, j), enter, exit: length });
  return { length, steps };
}
