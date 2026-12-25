import { Rng } from '../core/rng';
import type { Ctx } from './pixels';
import { pixelText } from './pixels';

export type BackdropName =
  'bits' | 'scanlines' | 'rings' | 'stars' | 'grid' | 'shafts' | 'bubbles' | 'tears';

/** A drifting detail; positions are fractions of the screen, `z` is depth. */
interface Mote {
  x: number;
  y: number;
  z: number;
  bits: string;
}

interface Scene {
  ctx: Ctx;
  view: { x: number; y: number };
  w: number;
  h: number;
  scale: number;
  time: number;
  color: string;
  /** Middle of the map, in world units. */
  centre: number;
  motes: readonly Mote[];
}

export function makeMotes(): Mote[] {
  const rng = new Rng(0xb175);
  return Array.from({ length: 46 }, () => ({
    x: rng.next(),
    y: rng.next(),
    z: rng.range(0.25, 0.6),
    bits: Array.from({ length: rng.int(4, 9) }, () => rng.pick(['0', '1'])).join(''),
  }));
}

const mod = (v: number, m: number): number => ((v % m) + m) % m;

/** Screen position of a mote: it moves slower than the walls and wraps around. */
function place(s: Scene, m: Mote, rise: number, margin: number): [number, number] {
  const k = m.z * s.scale;
  const spanX = s.w + margin * 2;
  const spanY = s.h + margin * 2;
  return [
    mod(m.x * spanX - s.view.x * k, spanX) - margin,
    mod(m.y * spanY - s.view.y * k - s.time * rise * k, spanY) - margin,
  ];
}

function lattice(s: Scene, gap: number, visit: (x: number, y: number) => void): void {
  const step = gap * s.scale;
  for (let y = -mod(s.view.y, gap) * s.scale; y < s.h; y += step) {
    for (let x = -mod(s.view.x, gap) * s.scale; x < s.w; x += step) visit(x, y);
  }
}

/** All of them stay dark and slow: the background must never look like a threat. */
const BACKDROPS: Record<BackdropName, (s: Scene) => void> = {
  bits(s) {
    for (const m of s.motes) {
      const px = 2.2 * m.z * s.scale;
      const [x, y] = place(s, m, -60, 100 * s.scale);
      for (let i = 0; i < m.bits.length; i++) {
        pixelText(s.ctx, m.bits[i]!, x, y + i * px * 9, px);
      }
    }
    const dot = Math.max(1.5, 2.6 * s.scale);
    s.ctx.beginPath();
    lattice(s, 64, (x, y) => s.ctx.rect(x, y, dot, dot));
    s.ctx.fill();
  },
  scanlines(s) {
    const step = 9 * s.scale;
    s.ctx.globalAlpha = 0.3;
    s.ctx.beginPath();
    for (let y = -mod(s.view.y, 9) * s.scale; y < s.h; y += step) s.ctx.rect(0, y, s.w, step * 0.3);
    s.ctx.fill();
    s.ctx.globalAlpha = 0.16;
    s.ctx.fillRect(0, mod(s.time * 70 * s.scale, s.h * 1.4) - s.h * 0.2, s.w, s.h * 0.16);
  },
  rings(s) {
    const x = (s.centre - s.view.x) * s.scale;
    const y = (s.centre - s.view.y) * s.scale;
    s.ctx.lineWidth = 1.5 * s.scale;
    s.ctx.beginPath();
    for (let r = 60; r < s.centre * 1.5; r += 60) {
      s.ctx.moveTo(x + r * s.scale, y);
      s.ctx.arc(x, y, r * s.scale, 0, Math.PI * 2);
    }
    s.ctx.stroke();
    // The platter turns: one slow, faint sector.
    const a = s.time * 0.5;
    s.ctx.globalAlpha = 0.35;
    s.ctx.beginPath();
    s.ctx.moveTo(x, y);
    s.ctx.arc(x, y, s.centre * 1.5 * s.scale, a, a + 0.5);
    s.ctx.fill();
  },
  stars(s) {
    for (const m of s.motes) {
      const [x, y] = place(s, m, 0, 90 * s.scale);
      const r = 5 * m.z * s.scale;
      s.ctx.fillRect(x - r / 2, y - r / 2, r, r);
      s.ctx.fillRect(mod(x * 1.7 + 300, s.w), mod(y * 1.3 + 170, s.h), r * 0.6, r * 0.6);
      // Some stars are packets, travelling along a line.
      if (m.z < 0.45) continue;
      const run = mod(s.time * 0.25 + m.x, 1) * 80 * s.scale;
      s.ctx.fillRect(x, y - 0.5, 80 * s.scale, 1);
      s.ctx.fillRect(x + run - 5 * s.scale, y - 1.5 * s.scale, 10 * s.scale, 3 * s.scale);
    }
  },
  grid(s) {
    const line = Math.max(1, 1.4 * s.scale);
    s.ctx.globalAlpha = 0.55;
    s.ctx.beginPath();
    for (let x = -mod(s.view.x, 72) * s.scale; x < s.w; x += 72 * s.scale)
      s.ctx.rect(x, 0, line, s.h);
    for (let y = -mod(s.view.y, 72) * s.scale; y < s.h; y += 72 * s.scale)
      s.ctx.rect(0, y, s.w, line);
    s.ctx.fill();
    s.ctx.globalAlpha = 0.22;
    for (const m of s.motes) {
      const side = 90 * m.z * s.scale;
      const [x, y] = place(s, m, 0, 60 * s.scale);
      s.ctx.fillRect(x, y, side, side);
    }
  },
  shafts(s) {
    s.ctx.globalAlpha = 0.17;
    s.ctx.beginPath();
    for (const m of s.motes) {
      if (m.z > 0.42) continue;
      const [x] = place(s, m, 0, 300 * s.scale);
      const width = 150 * m.z * s.scale;
      s.ctx.moveTo(x + s.h * 0.4, 0);
      s.ctx.lineTo(x + s.h * 0.4 + width, 0);
      s.ctx.lineTo(x + width, s.h);
      s.ctx.lineTo(x, s.h);
    }
    s.ctx.fill();
  },
  bubbles(s) {
    s.ctx.lineWidth = 2 * s.scale;
    s.ctx.beginPath();
    for (const m of s.motes) {
      const r = 26 * m.z * m.z * 2 * s.scale;
      const [x, y] = place(s, m, 45, 40 * s.scale);
      const sway = Math.sin(s.time * 0.9 + m.x * 20) * 9 * s.scale;
      s.ctx.moveTo(x + sway + r, y);
      s.ctx.arc(x + sway, y, r, 0, Math.PI * 2);
    }
    s.ctx.stroke();
  },
  tears(s) {
    // Bands slide at different speeds; nothing flashes.
    s.ctx.globalAlpha = 0.5;
    for (const m of s.motes) {
      const [x, y] = place(s, m, 0, 160 * s.scale);
      const slide = Math.sin(s.time * 0.4 + m.y * 9) * 70 * s.scale;
      s.ctx.fillRect(x + slide, y, 330 * m.z * s.scale, 8 * m.z * s.scale);
      s.ctx.fillRect(x - slide, y + 9 * s.scale, 120 * m.z * s.scale, 3 * s.scale);
    }
  },
};

export function drawBackdrop(name: BackdropName, scene: Scene): void {
  scene.ctx.fillStyle = scene.color;
  scene.ctx.strokeStyle = scene.color;
  BACKDROPS[name](scene);
  scene.ctx.globalAlpha = 1;
}
