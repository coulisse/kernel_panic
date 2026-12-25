import { describe, expect, it } from 'vitest';
import { gateDef, GATES } from '../src/render/gates';
import { levelLook } from '../src/render/look';
import { THEME_NAMES, THEMES } from '../src/render/themes';
import { MAX_LEVEL } from '../src/sim/difficulty';

const levels = Array.from({ length: MAX_LEVEL }, (_, i) => i + 1);

describe('look of the levels', () => {
  it('shows every theme and every gate before repeating one, never twice in a row', () => {
    for (let seed = 0; seed < 300; seed++) {
      const looks = levels.map((level) => levelLook(seed, level));
      expect(new Set(looks.slice(0, THEME_NAMES.length).map((l) => l.theme)).size).toBe(
        THEME_NAMES.length,
      );
      expect(new Set(looks.slice(0, GATES.length).map((l) => l.gate)).size).toBe(GATES.length);
      for (let i = 1; i < looks.length; i++) {
        expect(looks[i]!.theme).not.toBe(looks[i - 1]!.theme);
        expect(looks[i]!.gate).not.toBe(looks[i - 1]!.gate);
      }
    }
  });

  it('is the same for the same seed', () => {
    expect(levelLook(7, 5)).toEqual(levelLook(7, 5));
  });

  it.each(GATES)('%s shows signals that match its logic', (kind) => {
    const { output, on, off } = gateDef(kind);
    expect(output(...on)).toBe(true);
    expect(output(...off)).toBe(false);
  });

  it.each(THEME_NAMES)('%s keeps hot colours for threats and a bright edge', (name) => {
    const { edge, trace, board } = THEMES[name].palette;
    for (const color of [edge, trace, board]) {
      const [r, g, b] = [1, 3, 5].map((i) => parseInt(color.slice(i, i + 2), 16));
      expect(r!, color).toBeLessThanOrEqual(Math.max(g!, b!));
    }
    const light = [1, 3, 5].reduce((sum, i) => sum + parseInt(edge.slice(i, i + 2), 16), 0);
    expect(light).toBeGreaterThan(380);
  });
});
