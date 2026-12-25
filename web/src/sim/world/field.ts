import type { Vec } from '../../core/math';
import { clamp } from '../../core/math';
import type { Field } from './types';

/** Bilinear distance to the closest wall; negative inside walls and outside the map. */
export function sampleField(f: Field, x: number, y: number): number {
  const max = f.cols - 1;
  const gx = x / f.cell;
  const gy = y / f.cell;
  if (gx < 0 || gy < 0 || gx > max || gy > max) return -f.cell;
  const ix = Math.min(max - 1, Math.floor(gx));
  const iy = Math.min(max - 1, Math.floor(gy));
  const fx = gx - ix;
  const fy = gy - iy;
  const i = iy * f.cols + ix;
  const d = f.dist;
  const top = d[i]! * (1 - fx) + d[i + 1]! * fx;
  const bottom = d[i + f.cols]! * (1 - fx) + d[i + f.cols + 1]! * fx;
  return top * (1 - fy) + bottom * fy;
}

/** Unit vector pointing away from the closest wall. */
export function fieldNormal(f: Field, x: number, y: number): Vec {
  const e = f.cell * 0.5;
  const nx = sampleField(f, x + e, y) - sampleField(f, x - e, y);
  const ny = sampleField(f, x, y + e) - sampleField(f, x, y - e);
  const len = Math.hypot(nx, ny);
  return len < 1e-6 ? { x: 0, y: 0 } : { x: nx / len, y: ny / len };
}

/** Distance along the ray before it gets within `radius` of a wall, up to `max`. */
export function raycast(
  f: Field,
  x: number,
  y: number,
  angle: number,
  max: number,
  radius = 0,
): number {
  const dx = Math.cos(angle);
  const dy = Math.sin(angle);
  let t = 0;
  for (let i = 0; i < 200 && t < max; i++) {
    const d = sampleField(f, x + dx * t, y + dy * t) - radius;
    if (d < 1) return t;
    // Slightly less than the full distance, since interpolation can overestimate it.
    t += Math.max(2, d * 0.9);
  }
  return Math.min(t, max);
}

export function lineOfSight(f: Field, a: Vec, b: Vec, radius = 0): boolean {
  const len = Math.hypot(b.x - a.x, b.y - a.y);
  return raycast(f, a.x, a.y, Math.atan2(b.y - a.y, b.x - a.x), len, radius) >= len;
}

export function nodeIndex(f: Field, x: number, y: number): number {
  const max = f.cols - 1;
  const ix = clamp(Math.round(x / f.cell), 0, max);
  const iy = clamp(Math.round(y / f.cell), 0, max);
  return iy * f.cols + ix;
}

export function nodePosition(f: Field, i: number): Vec {
  return { x: (i % f.cols) * f.cell, y: Math.floor(i / f.cols) * f.cell };
}

/**
 * Rebuilds true distances from the sign of the field (fast sweeping). Shapes only provide rough
 * values, while the ship's hitbox needs exact ones.
 */
export function redistance(f: Field): void {
  const { cols, cell, dist } = f;
  const n = cols * cols;
  const out = new Float32Array(n).fill(Infinity);
  const crossing = (a: number, b: number): number =>
    a > 0 === b > 0 ? Infinity : (cell * Math.abs(a)) / Math.max(1e-6, Math.abs(a) + Math.abs(b));

  for (let y = 0; y < cols; y++) {
    for (let x = 0; x < cols; x++) {
      const i = y * cols + x;
      const v = dist[i]!;
      const h = Math.min(
        x > 0 ? crossing(v, dist[i - 1]!) : Infinity,
        x < cols - 1 ? crossing(v, dist[i + 1]!) : Infinity,
      );
      const k = Math.min(
        y > 0 ? crossing(v, dist[i - cols]!) : Infinity,
        y < cols - 1 ? crossing(v, dist[i + cols]!) : Infinity,
      );
      if (h === Infinity && k === Infinity) continue;
      out[i] = h === Infinity ? k : k === Infinity ? h : (h * k) / Math.max(1e-6, Math.hypot(h, k));
    }
  }

  const fixed = out.map((v) => (v === Infinity ? 0 : 1));
  const relax = (x: number, y: number): void => {
    const i = y * cols + x;
    if (fixed[i]) return;
    const a = Math.min(x > 0 ? out[i - 1]! : Infinity, x < cols - 1 ? out[i + 1]! : Infinity);
    const b = Math.min(y > 0 ? out[i - cols]! : Infinity, y < cols - 1 ? out[i + cols]! : Infinity);
    const lo = Math.min(a, b);
    if (lo === Infinity) return;
    const gap = Math.abs(a - b);
    const d = gap >= cell ? lo + cell : (a + b + Math.sqrt(2 * cell * cell - gap * gap)) / 2;
    if (d < out[i]!) out[i] = d;
  };
  for (let pass = 0; pass < 2; pass++) {
    for (let y = 0; y < cols; y++) for (let x = 0; x < cols; x++) relax(x, y);
    for (let y = 0; y < cols; y++) for (let x = cols - 1; x >= 0; x--) relax(x, y);
    for (let y = cols - 1; y >= 0; y--) for (let x = cols - 1; x >= 0; x--) relax(x, y);
    for (let y = cols - 1; y >= 0; y--) for (let x = 0; x < cols; x++) relax(x, y);
  }
  for (let i = 0; i < n; i++) dist[i] = dist[i]! > 0 ? out[i]! : -out[i]!;
}

/**
 * Labels the 4-connected areas where the field exceeds `threshold`. Labels start at 1 and
 * `sizes[label - 1]` is the number of nodes.
 */
export function labelAreas(f: Field, threshold: number): { labels: Int32Array; sizes: number[] } {
  const { cols, dist } = f;
  const labels = new Int32Array(cols * cols);
  const stack: number[] = [];
  const sizes: number[] = [];
  for (let start = 0; start < labels.length; start++) {
    if (labels[start] || dist[start]! <= threshold) continue;
    const label = sizes.length + 1;
    let size = 0;
    labels[start] = label;
    stack.push(start);
    while (stack.length > 0) {
      const i = stack.pop()!;
      size++;
      forEachNeighbour(cols, i, (j) => {
        if (!labels[j] && dist[j]! > threshold) {
          labels[j] = label;
          stack.push(j);
        }
      });
    }
    sizes.push(size);
  }
  return { labels, sizes };
}

export function forEachNeighbour(cols: number, i: number, visit: (j: number) => void): void {
  const x = i % cols;
  if (x > 0) visit(i - 1);
  if (x < cols - 1) visit(i + 1);
  if (i >= cols) visit(i - cols);
  if (i < cols * (cols - 1)) visit(i + cols);
}

/** Steps from `from` to every node above `threshold`; -1 marks unreachable nodes. */
export function stepsFrom(f: Field, from: number, threshold: number): Int32Array {
  const steps = new Int32Array(f.cols * f.cols).fill(-1);
  const queue = new Int32Array(steps.length);
  let head = 0;
  let tail = 0;
  steps[from] = 0;
  queue[tail++] = from;
  while (head < tail) {
    const i = queue[head++]!;
    forEachNeighbour(f.cols, i, (j) => {
      if (steps[j] === -1 && f.dist[j]! > threshold) {
        steps[j] = steps[i]! + 1;
        queue[tail++] = j;
      }
    });
  }
  return steps;
}
