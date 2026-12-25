import type { Field } from '../sim/world/types';
import type { Ctx } from './pixels';

export interface Box {
  x: number;
  y: number;
  w: number;
  h: number;
}

/** Node range of the field covering a rectangle, with a margin of one cell. */
function range(f: Field, from: number, to: number): [number, number] {
  return [
    Math.max(0, Math.floor(from / f.cell) - 1),
    Math.min(f.cols - 1, Math.ceil(to / f.cell) + 1),
  ];
}

/**
 * Marching squares over the collision field. `fill` traces the area below `iso` as cell polygons,
 * otherwise only the outline is traced. The caller fills or strokes the resulting path.
 */
export function traceField(ctx: Ctx, f: Field, iso: number, box: Box, fill: boolean): void {
  const [x0, x1] = range(f, box.x, box.x + box.w);
  const [y0, y1] = range(f, box.y, box.y + box.h);
  const c = f.cell;
  ctx.beginPath();
  for (let iy = y0; iy < y1; iy++) {
    // Runs of fully solid cells are merged into one rectangle.
    let solidFrom = -1;
    const flush = (end: number): void => {
      if (solidFrom >= 0) ctx.rect(solidFrom * c, iy * c, (end - solidFrom) * c, c);
      solidFrom = -1;
    };
    for (let ix = x0; ix < x1; ix++) {
      const i = iy * f.cols + ix;
      const v = [f.dist[i]!, f.dist[i + 1]!, f.dist[i + f.cols + 1]!, f.dist[i + f.cols]!];
      const inside = v.map((d) => d <= iso);
      const count = inside.filter(Boolean).length;
      if (count === 4) {
        if (fill && solidFrom < 0) solidFrom = ix;
        continue;
      }
      if (fill) flush(ix);
      if (count === 0) continue;

      const corners = [
        [ix * c, iy * c],
        [(ix + 1) * c, iy * c],
        [(ix + 1) * c, (iy + 1) * c],
        [ix * c, (iy + 1) * c],
      ] as const;
      const polygon: [number, number][] = [];
      const cuts: [number, number][] = [];
      for (let k = 0; k < 4; k++) {
        const n = (k + 1) % 4;
        const [ax, ay] = corners[k]!;
        const [bx, by] = corners[n]!;
        if (inside[k]) polygon.push([ax, ay]);
        if (inside[k] !== inside[n]) {
          const t = (iso - v[k]!) / (v[n]! - v[k]!);
          const p: [number, number] = [ax + (bx - ax) * t, ay + (by - ay) * t];
          polygon.push(p);
          cuts.push(p);
        }
      }
      if (fill) {
        polygon.forEach(([x, y], k) => (k === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y)));
        ctx.closePath();
      } else {
        for (let k = 0; k + 1 < cuts.length; k += 2) {
          ctx.moveTo(...cuts[k]!);
          ctx.lineTo(...cuts[k + 1]!);
        }
      }
    }
    if (fill) flush(x1);
  }
}
