import type { Vec } from '../../core/math';
import { TAU } from '../../core/math';
import { mixSeed, Rng } from '../../core/rng';
import { makeNoise } from './noise';
import type { WorldKind, WorldSpec } from './types';
import { CELL } from './types';

/** Rough signed distance to the walls: positive in open space, negative inside a wall. */
type Shape = (x: number, y: number) => number;

/** Neighbouring tiles overlap by this much, so no seam opens between them. */
const OVERLAP = 5;

/** Threshold that leaves the given share of `values` below it. */
function quantile(values: number[], share: number): number {
  const sorted = [...values].sort((a, b) => a - b);
  return sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * share))]!;
}

function curves(spec: WorldSpec): Shape {
  const noise = makeNoise(spec.seed);
  const scale = spec.feature * 1.7;
  const samples: number[] = [];
  for (let y = CELL; y < spec.size; y += 48) {
    for (let x = CELL; x < spec.size; x += 48) samples.push(noise(x / scale, y / scale));
  }
  const limit = quantile(samples, spec.openness);
  return (x, y) => (limit - noise(x / scale, y / scale)) * scale * 0.6;
}

/** Which tiles of a grid are solid; noise makes them clump instead of looking like static. */
function solidTiles(spec: WorldSpec, centre: (col: number, row: number) => Vec, reach: number) {
  const noise = makeNoise(spec.seed);
  const jitter = new Rng(mixSeed(spec.seed, 77));
  const side = reach * 2 + 1;
  const values = new Float64Array(side * side).fill(-Infinity);
  const inside: number[] = [];
  for (let row = -reach; row <= reach; row++) {
    for (let col = -reach; col <= reach; col++) {
      const c = centre(col, row);
      if (c.x < -spec.feature || c.y < -spec.feature) continue;
      if (c.x > spec.size + spec.feature || c.y > spec.size + spec.feature) continue;
      const s = spec.feature * 2.4;
      const value = noise(c.x / s, c.y / s) + jitter.range(-0.35, 0.35);
      values[(row + reach) * side + col + reach] = value;
      inside.push(value);
    }
  }
  const limit = quantile(inside, spec.openness);
  return (col: number, row: number): boolean => {
    if (Math.abs(col) > reach || Math.abs(row) > reach) return false;
    return values[(row + reach) * side + col + reach]! > limit;
  };
}

function squares(spec: WorldSpec, rotation: number): Shape {
  const s = spec.feature * 0.8;
  const cos = Math.cos(rotation);
  const sin = Math.sin(rotation);
  const half = s / 2 + OVERLAP;
  const solid = solidTiles(
    spec,
    (col, row) => ({
      x: (col + 0.5) * s * cos - (row + 0.5) * s * sin,
      y: (col + 0.5) * s * sin + (row + 0.5) * s * cos,
    }),
    Math.ceil((spec.size / s) * 1.5) + 1,
  );
  return (x, y) => {
    const u = x * cos + y * sin;
    const v = -x * sin + y * cos;
    const col = Math.floor(u / s);
    const row = Math.floor(v / s);
    let d = s;
    for (let r = row - 1; r <= row + 1; r++) {
      for (let c = col - 1; c <= col + 1; c++) {
        if (!solid(c, r)) continue;
        const qx = Math.abs(u - (c + 0.5) * s) - half;
        const qy = Math.abs(v - (r + 0.5) * s) - half;
        const box = Math.hypot(Math.max(qx, 0), Math.max(qy, 0)) + Math.min(Math.max(qx, qy), 0);
        d = Math.min(d, box);
      }
    }
    return d;
  };
}

function hexagons(spec: WorldSpec): Shape {
  const apothem = spec.feature * 0.45;
  const w = apothem * 2;
  const h = apothem * Math.sqrt(3);
  const centre = (col: number, row: number): Vec => ({
    x: (col + (row & 1 ? 0.5 : 0)) * w,
    y: row * h,
  });
  const solid = solidTiles(spec, centre, Math.ceil(spec.size / h) + 2);
  return (x, y) => {
    const row = Math.round(y / h);
    const col = Math.round(x / w);
    let d = w;
    for (let r = row - 2; r <= row + 2; r++) {
      for (let c = col - 2; c <= col + 2; c++) {
        if (!solid(c, r)) continue;
        const p = centre(c, r);
        const dx = Math.abs(x - p.x);
        const dy = Math.abs(y - p.y);
        d = Math.min(d, Math.max(dx, dx * 0.5 + dy * 0.8660254) - apothem - OVERLAP);
      }
    }
    return d;
  };
}

function voronoi(spec: WorldSpec): Shape {
  const s = spec.feature;
  const rng = new Rng(spec.seed);
  const noise = makeNoise(mixSeed(spec.seed, 5));
  const n = Math.ceil(spec.size / s) + 4;
  const sites: { x: number; y: number; solid: boolean; value: number }[] = [];
  for (let row = 0; row < n; row++) {
    for (let col = 0; col < n; col++) {
      const x = (col - 2 + rng.range(0.1, 0.9)) * s;
      const y = (row - 2 + rng.range(0.1, 0.9)) * s;
      const value = noise(x / (s * 2.2), y / (s * 2.2)) + rng.range(-0.4, 0.4);
      sites.push({ x, y, solid: false, value });
    }
  }
  const limit = quantile(
    sites.map((site) => site.value),
    spec.openness,
  );
  for (const site of sites) site.solid = site.value > limit;
  return (x, y) => {
    const col = Math.floor(x / s) + 2;
    const row = Math.floor(y / s) + 2;
    const near: typeof sites = [];
    let best: (typeof sites)[number] | undefined;
    let bestD = Infinity;
    for (let r = Math.max(0, row - 2); r <= Math.min(n - 1, row + 2); r++) {
      for (let c = Math.max(0, col - 2); c <= Math.min(n - 1, col + 2); c++) {
        const site = sites[r * n + c]!;
        near.push(site);
        const d = (x - site.x) ** 2 + (y - site.y) ** 2;
        if (d < bestD) {
          bestD = d;
          best = site;
        }
      }
    }
    if (!best) return -s;
    let edge = s;
    for (const site of near) {
      if (site.solid === best.solid) continue;
      const d = (x - site.x) ** 2 + (y - site.y) ** 2;
      const gap = Math.hypot(site.x - best.x, site.y - best.y);
      edge = Math.min(edge, (d - bestD) / (2 * gap));
    }
    return best.solid ? -edge : edge;
  };
}

/** Round chambers carved out of a solid block. */
function bubbles(spec: WorldSpec): Shape {
  const rng = new Rng(spec.seed);
  const chambers: { x: number; y: number; r: number }[] = [];
  const target = spec.size * spec.size * spec.openness;
  let area = 0;
  for (let i = 0; i < 400 && area < target * 1.25; i++) {
    const r = spec.feature * rng.range(0.55, 1.15);
    const x = rng.range(r * 0.6, spec.size - r * 0.6);
    const y = rng.range(r * 0.6, spec.size - r * 0.6);
    if (chambers.some((c) => Math.hypot(c.x - x, c.y - y) < (c.r + r) * 0.72)) continue;
    chambers.push({ x, y, r });
    area += (r * r * TAU) / 2;
  }
  return (x, y) => {
    let d = -spec.feature;
    for (const c of chambers) d = Math.max(d, c.r - Math.hypot(x - c.x, y - c.y));
    return d;
  };
}

const BUILDERS: Record<WorldKind, (spec: WorldSpec) => Shape> = {
  curves,
  square: (spec) => squares(spec, 0),
  diamonds: (spec) => squares(spec, TAU / 8),
  hex: hexagons,
  voronoi,
  bubble: bubbles,
};

export const makeShape = (spec: WorldSpec): Shape => BUILDERS[spec.kind](spec);

/** Hand-made arena, valid for every size: used when no random layout passes validation. */
export function fallbackShape(size: number): Shape {
  const pillars = [
    [0.3, 0.3],
    [0.7, 0.3],
    [0.5, 0.5],
    [0.3, 0.7],
    [0.7, 0.7],
  ] as const;
  return (x, y) =>
    Math.min(...pillars.map(([px, py]) => Math.hypot(x - px * size, y - py * size) - size * 0.06));
}
