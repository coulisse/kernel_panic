import { describe, expect, it } from 'vitest';
import { levelWorld, MAX_LEVEL } from '../src/sim/difficulty';
import { generateWorld } from '../src/sim/world/generate';
import { WORLD_KINDS } from '../src/sim/world/types';
import { validateWorld } from '../src/sim/world/validate';

// Long run, off by default: WORLD_SEEDS=1000 npx vitest run tests/world-bulk.test.ts -t hex
const seeds = Number(process.env.WORLD_SEEDS ?? 0);

describe.skipIf(seeds === 0)('bulk world validation', () => {
  it.each(WORLD_KINDS)(
    '%s',
    (kind) => {
      let fallbacks = 0;
      let retries = 0;
      let slowest = 0;
      const broken: string[] = [];
      for (let seed = 0; seed < seeds; seed++) {
        const spec = { ...levelWorld(seed, 1 + (seed % MAX_LEVEL)), kind };
        const start = performance.now();
        const world = generateWorld(spec);
        slowest = Math.max(slowest, performance.now() - start);
        if (world.fallback) fallbacks++;
        if (world.attempts > 1) retries++;
        const problems = validateWorld(world);
        if (problems.length > 0) broken.push(`${seed}: ${problems.join(', ')}`);
      }
      console.log(
        `${kind}: ${seeds} maps, ${retries} retried, ${fallbacks} fallbacks, slowest ${slowest.toFixed(0)} ms`,
      );
      expect(broken).toEqual([]);
      expect(fallbacks).toBeLessThan(seeds * 0.01 + 1);
    },
    1_200_000,
  );
});
