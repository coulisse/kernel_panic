import type { World } from '../sim/world/types';
import { traceField } from './contour';
import type { Palette } from './palette';
import { alpha } from './palette';
import type { Ctx } from './pixels';
import type { Theme } from './themes';

const CHUNK = 512;
const MAX_CHUNKS = 40;

/** Draws the walls in the style of a theme, in cached square pieces. */
export class Walls {
  private readonly chunks = new Map<string, { canvas: HTMLCanvasElement; used: number }>();
  private scale = 0;
  private clock = 0;

  constructor(
    private readonly world: World,
    private readonly theme: Theme,
  ) {}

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
    const p = this.theme.palette;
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
    // Everything outside the map is wall as well.
    ctx.rect(-CHUNK * 3, -CHUNK * 3, size + CHUNK * 6, CHUNK * 3);
    ctx.rect(-CHUNK * 3, size, size + CHUNK * 6, CHUNK * 3);
    ctx.rect(-CHUNK * 3, -1, CHUNK * 3, size + 2);
    ctx.rect(size, -1, CHUNK * 3, size + 2);
    ctx.clip();
    ctx.fillStyle = p.boardDeep;
    ctx.fillRect(x, y, CHUNK, CHUNK);
    outline(0, 90, alpha(p.board, 0.55));
    outline(0, 48, p.board);
    this.theme.fill(ctx, this.world, box, p);
    outline(0, 20, alpha(p.edge, 0.12));
    outline(0, 9, alpha(p.edge, 0.22));
    ctx.restore();
    this.theme.rim(ctx, outline, p);
    return canvas;
  }
}

/** Small picture of the whole map for the radar, one pixel per node. */
export function radarImage(world: World, palette: Palette): HTMLCanvasElement {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = world.cols;
  const ctx = canvas.getContext('2d')!;
  const image = ctx.createImageData(world.cols, world.cols);
  const n = parseInt(palette.edge.slice(1), 16);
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
