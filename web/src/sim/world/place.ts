import type { Vec } from '../../core/math';
import type { Rng } from '../../core/rng';
import { fieldNormal, nodeIndex, nodePosition, raycast, stepsFrom } from './field';
import type { Field, WallAnchor } from './types';
import { CLEARANCE } from './types';

export interface Placement {
  spawn: Vec;
  gate: Vec;
  enemySpawns: Vec[];
  anchors: WallAnchor[];
}

/** Picks up to `count` items at least `spacing` apart, in the given order. */
function spread<T extends Vec>(items: T[], spacing: number, count: number): T[] {
  const out: T[] = [];
  for (const p of items) {
    if (out.length >= count) break;
    if (out.every((q) => Math.hypot(p.x - q.x, p.y - q.y) >= spacing)) out.push(p);
  }
  return out;
}

export function place(f: Field, rng: Rng): Placement | null {
  const all = Array.from(f.dist.keys());
  const wide = all.filter((i) => f.dist[i]! >= 80);
  if (wide.length < 2) return null;
  const start = rng.pick(wide);
  // The farthest wide spot from anywhere is a good end of the map: start there.
  const first = stepsFrom(f, start, CLEARANCE);
  const byDistance = (steps: Int32Array): number[] =>
    wide.filter((i) => steps[i]! >= 0).sort((a, b) => steps[b]! - steps[a]!);
  const ends = byDistance(first);
  if (ends.length < 2) return null;
  const spawnNode = ends[rng.int(0, Math.floor(ends.length * 0.05))]!;
  const steps = stepsFrom(f, spawnNode, CLEARANCE);
  const targets = byDistance(steps);
  const gateNode = targets[rng.int(0, Math.floor(targets.length * 0.08))]!;

  const reachable = rng.shuffle(all.filter((i) => steps[i]! * f.cell > 420 && f.dist[i]! >= 44));
  const enemySpawns = spread(
    reachable.map((i) => nodePosition(f, i)),
    150,
    60,
  );

  const surface: WallAnchor[] = [];
  for (const i of rng.shuffle(all.filter((j) => f.dist[j]! > 0 && f.dist[j]! < f.cell))) {
    const p = nodePosition(f, i);
    const n = fieldNormal(f, p.x, p.y);
    if (n.x === 0 && n.y === 0) continue;
    const a = {
      x: p.x - n.x * f.dist[i]!,
      y: p.y - n.y * f.dist[i]!,
      nx: n.x,
      ny: n.y,
    };
    const px = a.x + n.x * 40;
    const py = a.y + n.y * 40;
    const node = nodeIndex(f, px, py);
    if (steps[node]! * f.cell < 480) continue;
    if (raycast(f, px, py, Math.atan2(n.y, n.x), 200) < 200) continue;
    surface.push(a);
  }
  return {
    spawn: nodePosition(f, spawnNode),
    gate: nodePosition(f, gateNode),
    enemySpawns,
    anchors: spread(surface, 320, 16),
  };
}
