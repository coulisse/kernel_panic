import type { Vec } from '../core/math';
import { mixSeed, Rng } from '../core/rng';
import { sampleField } from '../sim/world/field';
import type { World } from '../sim/world/types';
import type { Box } from './contour';
import type { Palette } from './palette';
import { alpha } from './palette';
import type { Ctx } from './pixels';
import { pixelText, textWidth } from './pixels';

interface Trace {
  points: Vec[];
  width: number;
}

interface Chip extends Vec {
  w: number;
  h: number;
  label: string;
}

/** Decoration printed on the walls: always the same for the same map. */
interface Artwork {
  traces: Trace[];
  chips: Chip[];
}

function drawArtwork(world: World): Artwork {
  const rng = new Rng(mixSeed(world.spec.seed, 0xb0a7d));
  const { size } = world.spec;
  const depth = (x: number, y: number): number => -sampleField(world, x, y);
  const chips: Chip[] = [];
  for (let i = 0; i < 1400 && chips.length < 70; i++) {
    const x = Math.round(rng.range(0, size) / 16) * 16;
    const y = Math.round(rng.range(0, size) / 16) * 16;
    const d = depth(x, y);
    if (d < 34) continue;
    const reach = Math.min(d - 16, 62);
    const long = reach * rng.range(0.75, 0.95);
    const short = Math.max(12, long * rng.range(0.4, 0.8));
    const [w, h] = rng.chance(0.5) ? [long, short] : [short, long];
    if (chips.some((c) => Math.abs(c.x - x) < c.w + w + 20 && Math.abs(c.y - y) < c.h + h + 20)) {
      continue;
    }
    const label = `${rng.pick(['U', 'IC', 'Q', 'X'])}${rng.int(1, 99)}`;
    chips.push({ x, y, w, h, label });
  }

  const inChip = (x: number, y: number): boolean =>
    chips.some((c) => Math.abs(c.x - x) < c.w + 10 && Math.abs(c.y - y) < c.h + 10);
  const traces: Trace[] = [];
  const used = new Set<string>();
  const wanted = (size / 100) ** 2 * 1.1;
  for (let i = 0; i < wanted * 6 && traces.length < wanted; i++) {
    let x = Math.round(rng.range(0, size) / 16) * 16;
    let y = Math.round(rng.range(0, size) / 16) * 16;
    if (depth(x, y) < 16 || inChip(x, y)) continue;
    // Routes run on a 16-unit lattice and only bend by 45 degrees, like real board tracks.
    let dir = rng.int(0, 7);
    const points = [{ x, y }];
    const steps = rng.int(4, 20);
    for (let s = 0; s < steps; s++) {
      if (rng.chance(0.22)) dir = (dir + rng.pick([1, 7])) % 8;
      const nx = x + Math.round(Math.cos((dir * Math.PI) / 4)) * 16;
      const ny = y + Math.round(Math.sin((dir * Math.PI) / 4)) * 16;
      if (depth(nx, ny) < 14 || inChip(nx, ny) || used.has(`${nx},${ny}`)) break;
      used.add(`${nx},${ny}`);
      x = nx;
      y = ny;
      points.push({ x, y });
    }
    if (points.length >= 3) traces.push({ points, width: rng.chance(0.15) ? 5 : 2.2 });
  }
  return { traces, chips };
}

const cache = new WeakMap<World, Artwork>();

/** Tracks, vias and chips. */
export function paintMotherboard(ctx: Ctx, world: World, box: Box, p: Palette): void {
  let art = cache.get(world);
  if (!art) cache.set(world, (art = drawArtwork(world)));
  paintTraces(ctx, box, p, art.traces);
  paintChips(ctx, box, p, art.chips);
}

function paintTraces(ctx: Ctx, box: Box, p: Palette, traces: Trace[]): void {
  const near = (v: Vec): boolean =>
    v.x > box.x - 160 &&
    v.x < box.x + box.w + 160 &&
    v.y > box.y - 160 &&
    v.y < box.y + box.h + 160;
  for (const trace of traces) {
    if (!trace.points.some(near)) continue;
    ctx.beginPath();
    trace.points.forEach((v, i) => (i === 0 ? ctx.moveTo(v.x, v.y) : ctx.lineTo(v.x, v.y)));
    ctx.lineWidth = trace.width;
    ctx.strokeStyle = p.trace;
    ctx.stroke();
    for (const end of [trace.points[0]!, trace.points.at(-1)!]) {
      ctx.beginPath();
      ctx.arc(end.x, end.y, trace.width + 2.4, 0, Math.PI * 2);
      ctx.fillStyle = alpha(p.edge, 0.65);
      ctx.fill();
      ctx.beginPath();
      ctx.arc(end.x, end.y, 1.9, 0, Math.PI * 2);
      ctx.fillStyle = p.boardDeep;
      ctx.fill();
    }
  }
}

function paintChips(ctx: Ctx, box: Box, p: Palette, chips: Chip[]): void {
  for (const c of chips) {
    if (c.x + c.w < box.x || c.x - c.w > box.x + box.w) continue;
    if (c.y + c.h < box.y || c.y - c.h > box.y + box.h) continue;
    ctx.fillStyle = alpha(p.edge, 0.55);
    if (c.w >= c.h) {
      for (let px = c.x - c.w + 5; px <= c.x + c.w - 7; px += 9) {
        ctx.fillRect(px, c.y - c.h - 5, 3.5, c.h * 2 + 10);
      }
    } else {
      for (let py = c.y - c.h + 5; py <= c.y + c.h - 7; py += 9) {
        ctx.fillRect(c.x - c.w - 5, py, c.w * 2 + 10, 3.5);
      }
    }
    ctx.fillStyle = p.void[1];
    ctx.fillRect(c.x - c.w, c.y - c.h, c.w * 2, c.h * 2);
    ctx.strokeStyle = alpha(p.trace, 0.9);
    ctx.lineWidth = 1.2;
    ctx.strokeRect(c.x - c.w + 3, c.y - c.h + 3, c.w * 2 - 6, c.h * 2 - 6);
    ctx.fillStyle = p.trace;
    ctx.beginPath();
    ctx.arc(c.x - c.w + 9, c.y - c.h + 9, 2.2, 0, Math.PI * 2);
    ctx.fill();
    if (textWidth(c.label, 1.6) < c.w * 2 - 22 && c.h > 13) {
      pixelText(ctx, c.label, c.x - textWidth(c.label, 1.6) / 2, c.y - 5.6, 1.6);
    }
  }
}
