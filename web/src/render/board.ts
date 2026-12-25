import type { Vec } from '../core/math';
import { mixSeed, Rng } from '../core/rng';
import { sampleField } from '../sim/world/field';
import type { World } from '../sim/world/types';
import { traceField } from './contour';
import type { Palette } from './palette';
import { alpha, PALETTES } from './palette';
import type { Ctx } from './pixels';
import { pixelText, textWidth } from './pixels';

const CHUNK = 512;
const MAX_CHUNKS = 40;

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

/** Draws the walls as a circuit board, in cached square pieces. */
export class Board {
  readonly palette: Palette;
  private readonly art: Artwork;
  private readonly chunks = new Map<string, { canvas: HTMLCanvasElement; used: number }>();
  private scale = 0;
  private clock = 0;

  constructor(private readonly world: World) {
    this.palette = PALETTES[world.spec.kind];
    this.art = drawArtwork(world);
  }

  /** Expects a context already transformed to world units. */
  draw(ctx: Ctx, view: { x: number; y: number; w: number; h: number }, scale: number): void {
    // Rebuilding on every small zoom change would stall, so the resolution moves in steps.
    const step = Math.min(2, Math.max(0.5, Math.ceil(scale * 4) / 4));
    if (step !== this.scale) {
      this.chunks.clear();
      this.scale = step;
    }
    this.clock++;
    const x0 = Math.floor(view.x / CHUNK);
    const y0 = Math.floor(view.y / CHUNK);
    const x1 = Math.floor((view.x + view.w) / CHUNK);
    const y1 = Math.floor((view.y + view.h) / CHUNK);
    for (let cy = y0; cy <= y1; cy++) {
      for (let cx = x0; cx <= x1; cx++) {
        // Half a unit of overlap hides the seam between neighbouring pieces.
        ctx.drawImage(this.chunk(cx, cy), cx * CHUNK, cy * CHUNK, CHUNK + 0.5, CHUNK + 0.5);
      }
    }
    this.prepare(x0 - 1, y0 - 1, x1 + 1, y1 + 1);
  }

  /** Paints one piece just outside the view, so that flying never waits for several at once. */
  private prepare(x0: number, y0: number, x1: number, y1: number): void {
    const last = Math.floor((this.world.spec.size + CHUNK / 2) / CHUNK);
    for (let cy = Math.max(-1, y0); cy <= Math.min(last, y1); cy++) {
      for (let cx = Math.max(-1, x0); cx <= Math.min(last, x1); cx++) {
        if (this.chunks.has(`${cx},${cy}`)) continue;
        this.chunk(cx, cy);
        return;
      }
    }
  }

  private chunk(cx: number, cy: number): HTMLCanvasElement {
    const key = `${cx},${cy}`;
    let entry = this.chunks.get(key);
    if (!entry) {
      if (this.chunks.size >= MAX_CHUNKS) {
        let oldest = '';
        let age = Infinity;
        for (const [k, c] of this.chunks) {
          if (c.used < age) [oldest, age] = [k, c.used];
        }
        this.chunks.delete(oldest);
      }
      entry = { canvas: this.paint(cx * CHUNK, cy * CHUNK), used: this.clock };
      this.chunks.set(key, entry);
    }
    entry.used = this.clock;
    return entry.canvas;
  }

  private paint(x: number, y: number): HTMLCanvasElement {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = Math.round(CHUNK * this.scale);
    const ctx = canvas.getContext('2d')!;
    const p = this.palette;
    const size = this.world.spec.size;
    ctx.scale(this.scale, this.scale);
    ctx.translate(-x, -y);
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    const box = { x: x - 40, y: y - 40, w: CHUNK + 80, h: CHUNK + 80 };
    const outline = (iso: number, width: number, style: string): void => {
      traceField(ctx, this.world, iso, box, false);
      ctx.lineWidth = width;
      ctx.strokeStyle = style;
      ctx.stroke();
    };

    // Light spilling from the edge onto the empty side.
    outline(0, 44, alpha(p.edge, 0.035));
    outline(0, 22, alpha(p.edge, 0.06));

    ctx.save();
    traceField(ctx, this.world, 0, box, true);
    // Everything outside the map is board as well.
    ctx.rect(-CHUNK * 3, -CHUNK * 3, size + CHUNK * 6, CHUNK * 3);
    ctx.rect(-CHUNK * 3, size, size + CHUNK * 6, CHUNK * 3);
    ctx.rect(-CHUNK * 3, -1, CHUNK * 3, size + 2);
    ctx.rect(size, -1, CHUNK * 3, size + 2);
    ctx.clip();
    ctx.fillStyle = p.boardDeep;
    ctx.fillRect(x, y, CHUNK, CHUNK);
    outline(0, 90, alpha(p.board, 0.55));
    outline(0, 48, p.board);
    this.paintTraces(ctx, box);
    this.paintChips(ctx, box);
    outline(0, 20, alpha(p.edge, 0.12));
    outline(0, 9, alpha(p.edge, 0.22));
    ctx.restore();

    outline(-11, 1.2, alpha(p.edge, 0.4));
    outline(0, 3, p.edge);
    outline(0, 1.1, '#ffffff');
    return canvas;
  }

  private paintTraces(ctx: Ctx, box: { x: number; y: number; w: number; h: number }): void {
    const p = this.palette;
    const near = (v: Vec): boolean =>
      v.x > box.x - 160 &&
      v.x < box.x + box.w + 160 &&
      v.y > box.y - 160 &&
      v.y < box.y + box.h + 160;
    for (const trace of this.art.traces) {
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

  private paintChips(ctx: Ctx, box: { x: number; y: number; w: number; h: number }): void {
    const p = this.palette;
    for (const c of this.art.chips) {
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
}

/** Small picture of the whole map for the radar, one pixel per node. */
export function radarImage(world: World): HTMLCanvasElement {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = world.cols;
  const ctx = canvas.getContext('2d')!;
  const image = ctx.createImageData(world.cols, world.cols);
  const n = parseInt(PALETTES[world.spec.kind].edge.slice(1), 16);
  for (let i = 0; i < world.dist.length; i++) {
    const d = world.dist[i]!;
    image.data[i * 4] = n >> 16;
    image.data[i * 4 + 1] = (n >> 8) & 255;
    image.data[i * 4 + 2] = n & 255;
    image.data[i * 4 + 3] = Math.abs(d) < world.cell * 0.9 ? 200 : d < 0 ? 60 : 0;
  }
  ctx.putImageData(image, 0, 0);
  return canvas;
}
