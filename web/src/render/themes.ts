import { mixSeed } from '../core/rng';
import type { World } from '../sim/world/types';
import type { BackdropName } from './backdrop';
import type { Box } from './contour';
import { traceField } from './contour';
import { paintMotherboard } from './motherboard';
import type { Palette } from './palette';
import { alpha } from './palette';
import type { Ctx } from './pixels';
import { pixelText } from './pixels';

type Outline = (iso: number, width: number, style: string) => void;

export interface Theme {
  palette: Palette;
  backdrop: BackdropName;
  /** Decorates the solid area. Must depend on world coordinates only: pieces meet at seams. */
  fill: (ctx: Ctx, world: World, box: Box, p: Palette) => void;
  /** Draws the line where the solid area ends. It always stays bright: it is what you hit. */
  rim: (ctx: Ctx, outline: Outline, p: Palette) => void;
}

const TAU = Math.PI * 2;

/** Repeatable number in 0..1 for a lattice cell. */
const noise = (world: World, x: number, y: number, salt = 0): number =>
  mixSeed(world.spec.seed, x, y, salt) / 0x1_0000_0000;

/** Visits the cells of a lattice that touch the box, with a margin of one cell. */
function cells(box: Box, w: number, h: number, visit: (cx: number, cy: number) => void): void {
  for (let cy = Math.floor(box.y / h) - 1; cy <= (box.y + box.h) / h; cy++) {
    for (let cx = Math.floor(box.x / w) - 1; cx <= (box.x + box.w) / w; cx++) visit(cx, cy);
  }
}

const neon = (_ctx: Ctx, outline: Outline, p: Palette): void => {
  outline(-11, 1.2, alpha(p.edge, 0.4));
  outline(0, 3, p.edge);
  outline(0, 1.1, '#ffffff');
};

// --- Source code --------------------------------------------------------------------------------

const WORDS =
  'IF ELSE FOR WHILE RETURN NULL VOID INT CHAR MALLOC FREE FORK EXEC KILL PANIC 0XDEAD 0XBEEF 0X00 GOTO SUDO PID TRAP IRQ MUTEX SPIN'.split(
    ' ',
  );
const words = new Map<string, HTMLCanvasElement>();

/** Text is slow to draw pixel by pixel, so every word is drawn once and then copied. */
function word(text: string, color: string): HTMLCanvasElement {
  const key = text + color;
  let image = words.get(key);
  if (!image) {
    image = document.createElement('canvas');
    image.width = text.length * 18;
    image.height = 21;
    const ctx = image.getContext('2d')!;
    ctx.fillStyle = color;
    pixelText(ctx, text, 0, 0, 3);
    words.set(key, image);
  }
  return image;
}

function paintCode(ctx: Ctx, world: World, box: Box, p: Palette): void {
  const colors = [p.trace, p.trace, p.dots, alpha(p.edge, 0.75)];
  // A line of code belongs to a block 480 units wide, with its own indentation.
  cells(box, 480, 19, (cx, cy) => {
    if (noise(world, cx, cy) < 0.12) return;
    let x = cx * 480 + Math.floor(noise(world, cx, Math.floor(cy / 4), 1) * 5) * 26;
    for (let i = 0; i < 7; i++) {
      const pick = noise(world, cx * 16 + i, cy, 2);
      if (pick < 0.16) break;
      const image = word(
        WORDS[Math.floor(pick * WORDS.length)]!,
        colors[Math.floor(noise(world, cx * 16 + i, cy, 3) * colors.length)]!,
      );
      const width = image.width * 0.6;
      if (x + width > (cx + 1) * 480) break;
      ctx.drawImage(image, x, cy * 19, width, image.height * 0.6);
      x += width + 11;
    }
  });
}

// --- Hard disk ----------------------------------------------------------------------------------

function paintDisk(ctx: Ctx, world: World, box: Box, p: Palette): void {
  const c = world.spec.size / 2;
  const far = Math.hypot(
    Math.max(Math.abs(box.x - c), Math.abs(box.x + box.w - c)),
    Math.max(Math.abs(box.y - c), Math.abs(box.y + box.h - c)),
  );
  const dx = Math.max(box.x - c, 0, c - box.x - box.w);
  const dy = Math.max(box.y - c, 0, c - box.y - box.h);
  const step = 22;
  for (let ring = Math.floor(Math.hypot(dx, dy) / step); ring * step < far; ring++) {
    const r = ring * step + step / 2;
    ctx.beginPath();
    ctx.arc(c, c, r, 0, TAU);
    ctx.lineWidth = step - 3;
    ctx.strokeStyle = ring % 2 ? p.board : p.boardDeep;
    ctx.stroke();
    // Written sectors: arcs of about the same length on every ring.
    const count = Math.max(6, Math.round((TAU * r) / 90));
    for (let i = 0; i < count; i++) {
      const v = noise(world, ring, i, 5);
      if (v > 0.34) continue;
      ctx.beginPath();
      ctx.arc(c, c, r, (i / count) * TAU, ((i + 0.25 + v * 2) / count) * TAU);
      ctx.lineWidth = v < 0.06 ? 7 : 3;
      ctx.strokeStyle = v < 0.06 ? alpha(p.edge, 0.7) : p.trace;
      ctx.stroke();
    }
  }
  ctx.beginPath();
  for (let i = 0; i < 16; i++) {
    const a = (i / 16) * TAU;
    ctx.moveTo(c + Math.cos(a) * 60, c + Math.sin(a) * 60);
    ctx.lineTo(c + Math.cos(a) * 9000, c + Math.sin(a) * 9000);
  }
  ctx.lineWidth = 5;
  ctx.strokeStyle = p.void[1];
  ctx.stroke();
}

// --- Network ------------------------------------------------------------------------------------

function paintNetwork(ctx: Ctx, world: World, box: Box, p: Palette): void {
  const gap = 92;
  const at = (cx: number, cy: number): [number, number] => [
    (cx + 0.15 + noise(world, cx, cy, 7) * 0.7) * gap,
    (cy + 0.15 + noise(world, cx, cy, 8) * 0.7) * gap,
  ];
  const wide = { x: box.x - gap, y: box.y - gap, w: box.w + gap * 2, h: box.h + gap * 2 };
  ctx.beginPath();
  cells(wide, gap, gap, (cx, cy) => {
    for (const [nx, ny] of [
      [1, 0],
      [0, 1],
      [1, 1],
      [-1, 1],
    ] as const) {
      // prettier-ignore
      if (noise(world, cx * 4 + nx, cy * 4 + ny, 9) > 0.55) continue;
      ctx.moveTo(...at(cx, cy));
      ctx.lineTo(...at(cx + nx, cy + ny));
    }
  });
  ctx.lineWidth = 1.6;
  ctx.strokeStyle = p.trace;
  ctx.stroke();
  cells(wide, gap, gap, (cx, cy) => {
    const [x, y] = at(cx, cy);
    const hub = noise(world, cx, cy, 10) < 0.14;
    ctx.beginPath();
    ctx.arc(x, y, hub ? 11 : 4, 0, TAU);
    ctx.fillStyle = hub ? p.boardDeep : p.trace;
    ctx.fill();
    if (!hub) return;
    ctx.lineWidth = 2.5;
    ctx.strokeStyle = alpha(p.edge, 0.8);
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(x, y, 18, 0, TAU);
    ctx.arc(x, y, 4, 0, TAU);
    ctx.lineWidth = 1;
    ctx.stroke();
  });
}

// --- Fragmented memory --------------------------------------------------------------------------

function paintHeap(ctx: Ctx, world: World, box: Box, p: Palette): void {
  const side = 72;
  const half = side / 2;
  const block = (x: number, y: number, w: number, h: number, v: number): void => {
    ctx.fillStyle = v < 0.2 ? p.void[1] : v < 0.6 ? p.board : v < 0.92 ? p.dots : p.trace;
    ctx.fillRect(x + 2, y + 2, w - 4, h - 4);
    if (v < 0.2) return;
    ctx.fillStyle = alpha(p.edge, 0.28);
    ctx.fillRect(x + 2, y + 2, w - 4, 3);
    ctx.fillRect(x + 2, y + 2, 3, h - 4);
  };
  cells(box, side, side, (cx, cy) => {
    const x = cx * side;
    const y = cy * side;
    const n = (i: number): number => noise(world, cx, cy, 20 + i);
    const split = n(0);
    if (split < 0.25) block(x, y, side, side, n(1));
    else if (split < 0.5) {
      block(x, y, side, half, n(1));
      block(x, y + half, side, half, n(2));
    } else if (split < 0.75) {
      block(x, y, half, side, n(1));
      block(x + half, y, half, side, n(2));
    } else {
      for (let i = 0; i < 4; i++) block(x + (i % 2) * half, y + (i >> 1) * half, half, half, n(i));
    }
  });
}

// --- Silicon crystal ----------------------------------------------------------------------------

function paintCrystal(ctx: Ctx, world: World, box: Box, p: Palette): void {
  const gap = 84;
  const at = (cx: number, cy: number): [number, number] => [
    (cx + noise(world, cx, cy, 30) * 0.75) * gap,
    (cy + noise(world, cx, cy, 31) * 0.75) * gap,
  ];
  const facet = (points: [number, number][], v: number): void => {
    ctx.beginPath();
    points.forEach(([x, y], i) => (i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y)));
    ctx.closePath();
    ctx.fillStyle = v < 0.45 ? p.boardDeep : v < 0.8 ? p.board : v < 0.96 ? p.dots : p.trace;
    ctx.fill();
    ctx.lineWidth = 1;
    ctx.strokeStyle = alpha(p.edge, 0.3);
    ctx.stroke();
  };
  cells({ x: box.x - gap, y: box.y - gap, w: box.w + gap, h: box.h + gap }, gap, gap, (cx, cy) => {
    const [a, b, c, d] = [at(cx, cy), at(cx + 1, cy), at(cx + 1, cy + 1), at(cx, cy + 1)];
    facet([a, b, d], noise(world, cx, cy, 32));
    facet([b, c, d], noise(world, cx, cy, 33));
  });
}

// --- Coolant ------------------------------------------------------------------------------------

/** Depth lines, like a sea chart: they follow the real distance from the wall. */
function paintCoolant(ctx: Ctx, world: World, box: Box, p: Palette): void {
  for (let i = 1; i <= 9; i++) {
    traceField(ctx, world, -i * 17, box, false);
    ctx.lineWidth = i % 3 === 0 ? 3.5 : 1.5;
    ctx.strokeStyle = alpha(p.edge, 0.42 - i * 0.034);
    ctx.stroke();
  }
}

// --- Corrupted sector ---------------------------------------------------------------------------

function paintCorruption(ctx: Ctx, world: World, box: Box, p: Palette): void {
  const row = 9;
  const colors = [p.board, p.board, p.dots, p.void[1], p.trace, alpha(p.edge, 0.55)];
  cells(box, 160, row, (cx, cy) => {
    // Neighbouring rows share a shift, which tears the pattern into bands.
    const shift = (noise(world, 0, Math.floor(cy / 5), 40) - 0.5) * 120;
    let x = cx * 160 + shift;
    for (let i = 0; i < 4; i++) {
      const v = noise(world, cx * 4 + i, cy, 41);
      ctx.fillStyle = colors[Math.floor(v * v * colors.length)]!;
      ctx.fillRect(x, cy * row, 6 + v * 60, row - 2);
      x += 40;
    }
  });
}

export const THEMES = {
  motherboard: {
    palette: {
      name: 'MOTHERBOARD',
      void: ['#07171a', '#02080a'],
      dots: '#14393b',
      board: '#0c3a38',
      boardDeep: '#082725',
      trace: '#1c7168',
      edge: '#2ff0be',
    },
    backdrop: 'bits',
    fill: paintMotherboard,
    rim: neon,
  },
  code: {
    palette: {
      name: 'SOURCE CODE',
      void: ['#031006', '#010502'],
      dots: '#0f4a1f',
      board: '#052410',
      boardDeep: '#031509',
      trace: '#1f8f3d',
      edge: '#4dff7c',
    },
    backdrop: 'scanlines',
    fill: paintCode,
    rim: (ctx, outline, p) => {
      ctx.lineCap = 'butt';
      outline(0, 7, alpha(p.edge, 0.3));
      ctx.setLineDash([9, 3]);
      outline(0, 4.5, p.edge);
      ctx.setLineDash([]);
    },
  },
  disk: {
    palette: {
      name: 'HARD DISK',
      void: ['#0e1318', '#040608'],
      dots: '#26323d',
      board: '#2b3742',
      boardDeep: '#1c252e',
      trace: '#667b90',
      edge: '#d3e4f5',
    },
    backdrop: 'rings',
    fill: paintDisk,
    rim: (_ctx, outline, p) => {
      outline(-7, 2, p.trace);
      outline(0, 4.5, p.edge);
    },
  },
  network: {
    palette: {
      name: 'DEEP NETWORK',
      void: ['#060a20', '#02030c'],
      dots: '#26357e',
      board: '#0b1440',
      boardDeep: '#070c29',
      trace: '#3556c8',
      edge: '#7da2ff',
    },
    backdrop: 'stars',
    fill: paintNetwork,
    rim: (_ctx, outline, p) => {
      outline(0, 6, alpha(p.edge, 0.35));
      outline(0, 2, '#ffffff');
    },
  },
  heap: {
    palette: {
      name: 'FRAGMENTED HEAP',
      void: ['#130a24', '#07030e'],
      dots: '#4a2a86',
      board: '#321b62',
      boardDeep: '#1d0f3b',
      trace: '#7a4bd0',
      edge: '#b78bff',
    },
    backdrop: 'grid',
    fill: paintHeap,
    rim: (_ctx, outline, p) => {
      outline(0, 8, p.void[1]);
      outline(0, 5, p.edge);
    },
  },
  crystal: {
    palette: {
      name: 'SILICON CRYSTAL',
      void: ['#0a1622', '#03070c'],
      dots: '#2d6583',
      board: '#1d4a66',
      boardDeep: '#123247',
      trace: '#5fa9c9',
      edge: '#c4f1ff',
    },
    backdrop: 'shafts',
    fill: paintCrystal,
    rim: (_ctx, outline, p) => {
      outline(0, 9, alpha(p.edge, 0.3));
      outline(0, 2.6, '#ffffff');
    },
  },
  coolant: {
    palette: {
      name: 'COOLANT LOOP',
      void: ['#03182b', '#010812'],
      dots: '#0f4a78',
      board: '#063a66',
      boardDeep: '#03223f',
      trace: '#1573b8',
      edge: '#45b4ff',
    },
    backdrop: 'bubbles',
    fill: paintCoolant,
    rim: (_ctx, outline, p) => {
      outline(0, 14, alpha(p.edge, 0.25));
      outline(0, 5, p.edge);
      outline(0, 2, '#ffffff');
    },
  },
  corruption: {
    palette: {
      name: 'CORRUPTED SECTOR',
      void: ['#0c0c12', '#040406'],
      dots: '#34344a',
      board: '#23232f',
      boardDeep: '#121218',
      trace: '#62628a',
      edge: '#e6e6ff',
    },
    backdrop: 'tears',
    fill: paintCorruption,
    rim: (ctx, outline, p) => {
      // Two shifted copies look like a badly aligned screen.
      ctx.translate(-4, 0);
      outline(0, 2.5, '#00b8d4');
      ctx.translate(8, 0);
      outline(0, 2.5, '#8f5bff');
      ctx.translate(-4, 0);
      outline(0, 3, p.edge);
    },
  },
} satisfies Record<string, Theme>;

export type ThemeName = keyof typeof THEMES;
export const THEME_NAMES = Object.keys(THEMES) as ThemeName[];
