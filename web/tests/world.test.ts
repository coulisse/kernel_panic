import { describe, expect, it } from 'vitest';
import { levelRules, levelWorld, MAX_LEVEL } from '../src/sim/difficulty';
import { fieldNormal, lineOfSight, raycast, sampleField } from '../src/sim/world/field';
import { generateWorld } from '../src/sim/world/generate';
import type { WorldKind, WorldSpec } from '../src/sim/world/types';
import { WORLD_KINDS } from '../src/sim/world/types';
import { validateWorld } from '../src/sim/world/validate';

const spec = (kind: WorldKind, seed: number, level = 1): WorldSpec => ({
  ...levelWorld(seed, level),
  kind,
  seed,
});

describe('level curve', () => {
  it('never gets easier from one level to the next', () => {
    for (let level = 2; level <= MAX_LEVEL; level++) {
      const a = levelRules(level - 1);
      const b = levelRules(level);
      expect(b.budget).toBeGreaterThan(a.budget);
      expect(b.wave).toBeGreaterThan(a.wave);
      expect(b.enemyHealth).toBeGreaterThan(a.enemyHealth);
      expect(b.waveGap).toBeLessThan(a.waveGap);
      expect(b.maxAlive).toBeGreaterThanOrEqual(a.maxAlive);
      expect(levelWorld(1, level).openness).toBeLessThan(levelWorld(1, level - 1).openness);
    }
  });

  it('shows every world kind once in the first six levels', () => {
    const kinds = [1, 2, 3, 4, 5, 6].map((level) => levelWorld(99, level).kind);
    expect(new Set(kinds).size).toBe(6);
  });
});

describe('world generator', () => {
  it('is reproducible', () => {
    for (const kind of WORLD_KINDS) {
      expect(generateWorld(spec(kind, 5))).toEqual(generateWorld(spec(kind, 5)));
    }
  });

  it('gives different maps to different seeds', () => {
    expect(generateWorld(spec('curves', 1)).dist).not.toEqual(
      generateWorld(spec('curves', 2)).dist,
    );
  });

  it.each(WORLD_KINDS)('makes valid %s maps along the whole curve', (kind) => {
    let fallbacks = 0;
    for (let i = 0; i < 20; i++) {
      const world = generateWorld(spec(kind, 1000 + i, i + 1));
      expect(validateWorld(world), `seed ${1000 + i}`).toEqual([]);
      if (world.fallback) fallbacks++;
    }
    expect(fallbacks).toBe(0);
  });

  it('stores real distances: pushing along the normal reaches the wall', () => {
    const world = generateWorld(spec('hex', 3));
    let checked = 0;
    for (const p of world.enemySpawns) {
      const d = sampleField(world, p.x, p.y);
      const n = fieldNormal(world, p.x, p.y);
      if (n.x === 0 && n.y === 0) continue;
      // On a ridge the gradient is ambiguous, so only clear cases are checked.
      const halfway = sampleField(world, p.x - (n.x * d) / 2, p.y - (n.y * d) / 2);
      if (Math.abs(halfway - d / 2) > 6) continue;
      checked++;
      expect(Math.abs(sampleField(world, p.x - n.x * d, p.y - n.y * d))).toBeLessThan(10);
    }
    expect(checked).toBeGreaterThan(5);
  });

  it('stops rays at walls', () => {
    const world = generateWorld(spec('square', 8));
    const { x, y } = world.spawn;
    for (let a = 0; a < 6; a += 0.5) {
      const t = raycast(world, x, y, a, 9999);
      expect(t).toBeLessThan(world.spec.size * Math.SQRT2);
      expect(sampleField(world, x + Math.cos(a) * t, y + Math.sin(a) * t)).toBeLessThan(6);
    }
    expect(lineOfSight(world, world.spawn, { x: -50, y: -50 })).toBe(false);
  });
});
