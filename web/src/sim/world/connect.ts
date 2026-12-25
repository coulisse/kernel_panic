import type { Vec } from '../../core/math';
import { clamp } from '../../core/math';
import { forEachNeighbour, labelAreas, nodePosition, redistance } from './field';
import type { Field } from './types';
import { CLEARANCE } from './types';

const CORRIDOR = 62;
/** Areas smaller than this many nodes are not worth a corridor. */
const MIN_AREA = 70;

function carve(f: Field, a: Vec, b: Vec): void {
  const dx = b.x - a.x;
  const dy = b.y - a.y;
  const len2 = Math.max(1, dx * dx + dy * dy);
  for (let i = 0; i < f.dist.length; i++) {
    const p = nodePosition(f, i);
    const t = clamp(((p.x - a.x) * dx + (p.y - a.y) * dy) / len2, 0, 1);
    const d = CORRIDOR - Math.hypot(p.x - a.x - dx * t, p.y - a.y - dy * t);
    if (d > f.dist[i]!) f.dist[i] = d;
  }
}

/** Finds the node of a connected area closest to area `label`, walking through walls if needed. */
function bridge(f: Field, labels: Int32Array, label: number, connected: Set<number>) {
  const from = new Int32Array(labels.length).fill(-1);
  const queue: number[] = [];
  for (let i = 0; i < labels.length; i++) {
    if (labels[i] === label) {
      from[i] = i;
      queue.push(i);
    }
  }
  for (let head = 0; head < queue.length; head++) {
    const i = queue[head]!;
    if (connected.has(labels[i]!)) return { a: from[i]!, b: i };
    forEachNeighbour(f.cols, i, (j) => {
      if (from[j] === -1) {
        from[j] = from[i]!;
        queue.push(j);
      }
    });
  }
  return null;
}

/**
 * Leaves exactly one flyable area: sizeable areas get a corridor, pockets are filled in.
 * Expects and leaves true distances in the field.
 */
export function connectAreas(f: Field): void {
  const { labels, sizes } = labelAreas(f, CLEARANCE);
  if (sizes.length === 0) return;
  const order = sizes
    .map((size, i) => ({ size, label: i + 1 }))
    .filter((area) => area.size >= MIN_AREA)
    .sort((a, b) => b.size - a.size);
  const main = order[0];
  if (!main) return;
  const connected = new Set([main.label]);
  for (const { label } of order.slice(1)) {
    const link = bridge(f, labels, label, connected);
    if (link) carve(f, nodePosition(f, link.a), nodePosition(f, link.b));
    connected.add(label);
  }
  redistance(f);

  // Whatever the ship could still not reach becomes wall, so nothing can get trapped there.
  const open = labelAreas(f, 0);
  const keep = open.sizes.indexOf(Math.max(...open.sizes)) + 1;
  for (let i = 0; i < f.dist.length; i++) {
    if (f.dist[i]! > 0 && open.labels[i] !== keep) f.dist[i] = -1;
  }
  redistance(f);
}
