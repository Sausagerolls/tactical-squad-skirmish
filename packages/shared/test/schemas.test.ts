import { describe, expect, it } from 'vitest';
import {
  GameMapSchema,
  GameStateSchema,
  MapPrefabSchema,
  PlayerActionSchema,
  PlayerViewSchema,
  SquadSchema,
  TileSchema,
  type GameState,
  type MapPrefab,
  type PlayerView,
} from '../src/index.ts';
import { board } from './helpers.ts';

const { grid } = board('.#', '..');
const wall = grid.tiles[1]!;
const floor = grid.tiles[0]!;

describe('PlayerActionSchema', () => {
  it('accepts each intent', () => {
    const actions = [
      { type: 'MOVE_UNIT', unitId: 'u1', path: [{ x: 1, y: 0 }] },
      { type: 'ATTACK', unitId: 'u1', targetUnitId: 'u2' },
      { type: 'INTERACT', unitId: 'u1', target: { x: 0, y: 0 } },
      { type: 'END_TURN' },
    ];
    for (const action of actions) expect(PlayerActionSchema.parse(action)).toEqual(action);
  });

  it('rejects results that a client tries to supply', () => {
    const cheat = { type: 'ATTACK', unitId: 'u1', targetUnitId: 'u2', damage: 99 };
    expect(PlayerActionSchema.safeParse(cheat).success).toBe(false);
  });

  it('rejects an empty path and fractional coordinates', () => {
    const move = (path: unknown) => ({ type: 'MOVE_UNIT', unitId: 'u1', path });
    expect(PlayerActionSchema.safeParse(move([])).success).toBe(false);
    expect(PlayerActionSchema.safeParse(move([{ x: 0.5, y: 0 }])).success).toBe(false);
  });
});

describe('TileSchema', () => {
  it('allows obstacle heights in half levels only', () => {
    expect(TileSchema.safeParse({ ...wall, obstacleHeight: 1.5 }).success).toBe(true);
    expect(TileSchema.safeParse({ ...wall, obstacleHeight: 0.3 }).success).toBe(false);
  });
});

describe('GameMapSchema', () => {
  it('checks the tile count and spawn bounds', () => {
    const map = { ...grid, spawns: [{ slot: 0, tiles: [{ x: 0, y: 0 }] }] };
    expect(GameMapSchema.safeParse(map).success).toBe(true);
    expect(GameMapSchema.safeParse({ ...map, width: 3 }).success).toBe(false);
    const outside = [{ slot: 0, tiles: [{ x: 2, y: 0 }] }];
    expect(GameMapSchema.safeParse({ ...map, spawns: outside }).success).toBe(false);
  });
});

describe('SquadSchema', () => {
  it('rejects duplicate member ids', () => {
    const member = { id: 'm1', templateId: 'scout', name: 'Ash' };
    const squad = { id: 's1', ownerId: 'p1', name: 'Alpha', members: [member] };
    expect(SquadSchema.safeParse(squad).success).toBe(true);
    expect(SquadSchema.safeParse({ ...squad, members: [member, member] }).success).toBe(false);
  });
});

describe('MapPrefabSchema', () => {
  const hut: MapPrefab = {
    id: 'hut',
    name: 'Hut',
    rows: ['###', '#.#', '# #'],
    legend: { '#': wall, '.': floor },
    markers: [{ kind: 'objective', x: 1, y: 1 }],
  };

  it('accepts a valid prefab', () => {
    expect(MapPrefabSchema.parse(hut)).toEqual(hut);
  });

  it.each([
    ['uneven rows', { rows: ['###', '#.'] }],
    ['an unknown symbol', { rows: ['##?'] }],
    ['a marker outside the footprint', { markers: [{ kind: 'spawn', x: 3, y: 0 }] }],
    ['a legend entry for space', { legend: { ...hut.legend, ' ': floor } }],
  ])('rejects %s', (_, change) => {
    expect(MapPrefabSchema.safeParse({ ...hut, ...change }).success).toBe(false);
  });
});

describe('PlayerViewSchema', () => {
  const rules = { mode: 'live', squadPointCap: 100, apPerTurn: 8, turnTimerSeconds: null } as const;
  const enemy = {
    id: 'u2',
    ownerId: 'p2',
    templateId: 'scout',
    name: 'Birch',
    position: { x: 1, y: 1 },
    health: 3,
  };
  const state: GameState = {
    matchId: 'm1',
    version: 0,
    rules,
    map: { ...grid, spawns: [] },
    players: [
      { id: 'p1', slot: 0, ap: 8, exploredTiles: [0] },
      { id: 'p2', slot: 1, ap: 0, exploredTiles: [] },
    ],
    units: [enemy],
    objective: { type: 'elimination' },
    turn: 1,
    activePlayerId: 'p1',
    rngState: 1,
    result: null,
  };
  const view: PlayerView = {
    matchId: 'm1',
    version: 0,
    rules,
    you: { id: 'p1', slot: 0, ap: 8 },
    opponentId: 'p2',
    map: { width: 2, height: 2, tiles: [floor, null, null, null], visibleTiles: [0] },
    ownUnits: [],
    visibleEnemies: [],
    objective: { type: 'elimination' },
    turn: 1,
    activePlayerId: 'p1',
    result: null,
  };

  it('accepts a view, and rejects raw game state', () => {
    expect(GameStateSchema.safeParse(state).success).toBe(true);
    expect(PlayerViewSchema.safeParse(view).success).toBe(true);
    expect(PlayerViewSchema.safeParse(state).success).toBe(false);
  });

  it('rejects a view that carries server-only fields', () => {
    expect(PlayerViewSchema.safeParse({ ...view, rngState: 1 }).success).toBe(false);
    expect(PlayerViewSchema.safeParse({ ...view, units: [enemy] }).success).toBe(false);
  });
});
