import { mixSeed, Rng } from '../../core/rng';
import { connectAreas } from './connect';
import { redistance } from './field';
import { place } from './place';
import { fallbackShape, makeShape } from './shapes';
import type { Field, World, WorldSpec } from './types';
import { CELL } from './types';
import { validateWorld } from './validate';

const MAX_ATTEMPTS = 8;
/** Thickness of the wall that closes the map. */
const BORDER = 48;

function buildField(size: number, shape: (x: number, y: number) => number): Field {
  const cols = Math.round(size / CELL) + 1;
  const dist = new Float32Array(cols * cols);
  for (let iy = 0; iy < cols; iy++) {
    for (let ix = 0; ix < cols; ix++) {
      const x = ix * CELL;
      const y = iy * CELL;
      const edge = Math.min(x, y, size - x, size - y) - BORDER;
      dist[iy * cols + ix] = Math.min(edge, shape(x, y));
    }
  }
  const field = { cell: CELL, cols, dist };
  redistance(field);
  return field;
}

function assemble(
  spec: WorldSpec,
  field: Field,
  rng: Rng,
  attempts: number,
  fallback: boolean,
): World | null {
  const placement = place(field, rng);
  return placement ? { spec, ...field, ...placement, attempts, fallback } : null;
}

/** Shape, connection, placement, validation; a bounded number of tries, then a safe arena. */
export function generateWorld(spec: WorldSpec): World {
  for (let attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
    const seed = attempt === 1 ? spec.seed : mixSeed(spec.seed, attempt);
    const field = buildField(spec.size, makeShape({ ...spec, seed }));
    connectAreas(field);
    const world = assemble(spec, field, new Rng(mixSeed(seed, 1)), attempt, false);
    if (world && validateWorld(world).length === 0) return world;
  }
  const field = buildField(spec.size, fallbackShape(spec.size));
  const world = assemble(spec, field, new Rng(spec.seed), MAX_ATTEMPTS, true);
  if (!world) throw new Error(`Fallback arena failed for size ${spec.size}`);
  return world;
}
