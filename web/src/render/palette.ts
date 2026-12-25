/**
 * Colour carries meaning. Themes only use cool hues, so these four always stand out:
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

export function alpha(hex: string, a: number): string {
  const n = parseInt(hex.slice(1), 16);
  return `rgba(${n >> 16},${(n >> 8) & 255},${n & 255},${a})`;
}
