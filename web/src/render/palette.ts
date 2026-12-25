import type { WorldKind } from '../sim/world/types';

/**
 * Colour carries meaning. Boards only use cool hues, so these four always stand out:
 * hot = it hurts, ship = you, loot = collect it, gate = the way out.
 */
export const HOT = '#ff3d5a';
export const EMBER = '#ff9a3c';
export const SHIP = '#35e4ff';
export const LOOT = '#ffdc4a';
export const GATE = '#b8ff5c';
export const INK = '#eafcff';

export interface Palette {
  /** Shown when the level starts. */
  name: string;
  /** Empty space, centre and edge of the screen. */
  void: [string, string];
  dots: string;
  board: string;
  boardDeep: string;
  trace: string;
  edge: string;
}

export const PALETTES: Record<WorldKind, Palette> = {
  curves: {
    name: 'POWER PLANE',
    void: ['#07171a', '#02080a'],
    dots: '#14393b',
    board: '#0c3a38',
    boardDeep: '#082725',
    trace: '#1c7168',
    edge: '#2ff0be',
  },
  square: {
    name: 'MEMORY BANK',
    void: ['#080f24', '#03050f'],
    dots: '#1a2a55',
    board: '#13295c',
    boardDeep: '#0c1b40',
    trace: '#2c56ac',
    edge: '#5b8dff',
  },
  hex: {
    name: 'HEAT SPREADER',
    void: ['#0d1217', '#040608'],
    dots: '#26323d',
    board: '#28333f',
    boardDeep: '#1a222b',
    trace: '#56697c',
    edge: '#c3d7ea',
  },
  diamonds: {
    name: 'CACHE LATTICE',
    void: ['#0e0b22', '#05040d'],
    dots: '#2b2658',
    board: '#2a2464',
    boardDeep: '#1b1745',
    trace: '#5449b0',
    edge: '#9d90ff',
  },
  voronoi: {
    name: 'BARE SILICON',
    void: ['#0a160d', '#030804'],
    dots: '#1c3b24',
    board: '#153d22',
    boardDeep: '#0d2816',
    trace: '#2e7a45',
    edge: '#63f58c',
  },
  bubble: {
    name: 'CAPACITOR FIELD',
    void: ['#06141f', '#02070c'],
    dots: '#143750',
    board: '#0f3450',
    boardDeep: '#092236',
    trace: '#23699a',
    edge: '#4cc4ff',
  },
};

export function alpha(hex: string, a: number): string {
  const n = parseInt(hex.slice(1), 16);
  return `rgba(${n >> 16},${(n >> 8) & 255},${n & 255},${a})`;
}
