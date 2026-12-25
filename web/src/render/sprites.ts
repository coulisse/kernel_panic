import { TAU } from '../core/math';
import type { EnemyKind } from '../sim/entities';
import { ENEMIES } from '../sim/entities';
import { alpha, EMBER, HOT, INK, LOOT, SHIP } from './palette';
import type { Ctx } from './pixels';

type Points = readonly (readonly [number, number])[];

function poly(ctx: Ctx, points: Points): void {
  ctx.beginPath();
  points.forEach(([x, y], i) => (i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y)));
  ctx.closePath();
}

const mirror = (points: Points): Points => [
  ...points,
  ...[...points].reverse().map(([x, y]) => [x, -y] as const),
];

/** Dark body, bright rim: one recipe for every hostile shape. */
function plate(ctx: Ctx, points: Points, rim: string, width = 2.4): void {
  poly(ctx, points);
  ctx.fillStyle = '#1c0610';
  ctx.fill();
  ctx.fillStyle = alpha(rim, 0.2);
  ctx.fill();
  ctx.lineWidth = width;
  ctx.strokeStyle = rim;
  ctx.stroke();
}

function core(ctx: Ctx, x: number, y: number, r: number, rim: string): void {
  ctx.beginPath();
  ctx.arc(x, y, r, 0, TAU);
  ctx.fillStyle = rim;
  ctx.fill();
  ctx.beginPath();
  ctx.arc(x, y, r * 0.5, 0, TAU);
  ctx.fillStyle = '#fff';
  ctx.fill();
}

/** Every kind has its own outline, so it can be told apart without relying on colour. */
const SHAPES: Record<EnemyKind, (ctx: Ctx, rim: string) => void> = {
  // A six-legged bug.
  drone(ctx, rim) {
    ctx.strokeStyle = rim;
    ctx.lineWidth = 2;
    for (const side of [-1, 1]) {
      for (const x of [-7, 0, 7]) {
        ctx.beginPath();
        ctx.moveTo(x, side * 7);
        ctx.lineTo(x + 2, side * 13);
        ctx.lineTo(x - 3, side * 17);
        ctx.stroke();
      }
    }
    plate(ctx, mirror([[14, 3], [8, 9], [-9, 9], [-14, 3]]), rim); // prettier-ignore
    core(ctx, 6, 0, 3.6, rim);
  },
  // A needle: all length, clearly pointing where it will go.
  dart(ctx, rim) {
    plate(ctx, mirror([[23, 0], [-4, 6], [-15, 13], [-10, 3]]), rim); // prettier-ignore
    core(ctx, -1, 0, 2.8, rim);
  },
  // A box with four muzzles.
  spammer(ctx, rim) {
    ctx.fillStyle = rim;
    for (const y of [-12, -4, 4, 12]) ctx.fillRect(12, y - 2, 10, 4);
    plate(ctx, mirror([[14, 15], [-10, 17], [-16, 9]]), rim); // prettier-ignore
    ctx.lineWidth = 1.6;
    poly(ctx, [[8, -9], [-3, 0], [8, 9]]); // prettier-ignore
    ctx.stroke();
    core(ctx, -8, 0, 3.4, rim);
  },
  // Two halves already coming apart.
  forker(ctx, rim) {
    for (const s of [-1, 1]) {
      plate(ctx, [[20, s * 5], [6, s * 22], [-14, s * 18], [-19, s * 5], [-5, s * 3]], rim); // prettier-ignore
      core(ctx, 1, s * 11, 3.4, rim);
    }
    ctx.beginPath();
    ctx.moveTo(-3, -4);
    ctx.lineTo(-3, 4);
    ctx.lineWidth = 3;
    ctx.stroke();
  },
  shard(ctx, rim) {
    plate(ctx, [[12, 0], [1, 8], [-11, 5], [-6, -6]], rim, 2); // prettier-ignore
  },
  // A toothed wheel.
  spinner(ctx, rim) {
    const points: [number, number][] = [];
    for (let i = 0; i < 24; i++) {
      const r = i % 4 < 2 ? 25 : 17;
      points.push([Math.cos((i / 24) * TAU) * r, Math.sin((i / 24) * TAU) * r]);
    }
    plate(ctx, points, rim);
    ctx.beginPath();
    ctx.arc(0, 0, 10, 0, TAU);
    ctx.lineWidth = 2;
    ctx.stroke();
    core(ctx, 0, 0, 5, rim);
  },
  // Only the rotating head: the socket is drawn against the wall.
  turret(ctx, rim) {
    plate(ctx, [[27, -4], [27, 4], [6, 6], [6, -6]], rim); // prettier-ignore
    const dome: [number, number][] = [];
    for (let i = 0; i < 8; i++) {
      dome.push([Math.cos(((i + 0.5) / 8) * TAU) * 15, Math.sin(((i + 0.5) / 8) * TAU) * 15]);
    }
    plate(ctx, dome, rim);
    core(ctx, 0, 0, 5, rim);
  },
};

const RESOLUTION = 2;

function bake(half: number, draw: (ctx: CanvasRenderingContext2D) => void): HTMLCanvasElement {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = half * 2 * RESOLUTION;
  const ctx = canvas.getContext('2d')!;
  ctx.scale(RESOLUTION, RESOLUTION);
  ctx.translate(half, half);
  ctx.lineJoin = 'round';
  ctx.lineCap = 'round';
  draw(ctx);
  return canvas;
}

function whiten(source: HTMLCanvasElement): HTMLCanvasElement {
  const canvas = document.createElement('canvas');
  canvas.width = source.width;
  canvas.height = source.height;
  const ctx = canvas.getContext('2d')!;
  ctx.drawImage(source, 0, 0);
  ctx.globalCompositeOperation = 'source-in';
  ctx.fillStyle = '#fff';
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  return canvas;
}

function glow(color: string): HTMLCanvasElement {
  return bake(32, (ctx) => {
    const g = ctx.createRadialGradient(0, 0, 0, 0, 0, 32);
    g.addColorStop(0, alpha(color, 0.9));
    g.addColorStop(0.25, alpha(color, 0.4));
    g.addColorStop(1, alpha(color, 0));
    ctx.fillStyle = g;
    ctx.fillRect(-32, -32, 64, 64);
  });
}

function bolt(color: string, length: number, width: number): HTMLCanvasElement {
  return bake(24, (ctx) => {
    ctx.shadowColor = color;
    ctx.shadowBlur = 14;
    ctx.strokeStyle = color;
    ctx.lineWidth = width;
    ctx.beginPath();
    ctx.moveTo(-length, 0);
    ctx.lineTo(length, 0);
    ctx.stroke();
    ctx.shadowBlur = 0;
    ctx.strokeStyle = '#fff';
    ctx.lineWidth = width * 0.45;
    ctx.stroke();
  });
}

export interface EnemySprite {
  normal: HTMLCanvasElement;
  flash: HTMLCanvasElement;
  half: number;
}

/** All pictures of the game, drawn once at start-up. */
export class Sprites {
  readonly ship: HTMLCanvasElement;
  readonly shipFlash: HTMLCanvasElement;
  readonly shot = bolt(SHIP, 9, 5);
  readonly hostile: HTMLCanvasElement;
  readonly loot: HTMLCanvasElement;
  readonly glowHot = glow(HOT);
  readonly glowEmber = glow(EMBER);
  readonly glowShip = glow(SHIP);
  readonly glowLoot = glow(LOOT);
  private readonly enemies = new Map<string, EnemySprite>();

  constructor() {
    this.ship = bake(40, (ctx) => {
      ctx.shadowColor = SHIP;
      ctx.shadowBlur = 16;
      // The silhouette is a mouse pointer: the one thing that belongs to the user.
      poly(ctx, mirror([[25, 0], [-9, 17], [-18, 14], [-10, 5]])); // prettier-ignore
      ctx.fillStyle = '#0b3d52';
      ctx.fill();
      ctx.shadowBlur = 0;
      ctx.lineWidth = 2.4;
      ctx.strokeStyle = INK;
      ctx.stroke();
      for (const s of [-1, 1]) {
        poly(ctx, [[14, s * 2.5], [-7, s * 12], [-12, s * 11], [-5, s * 3]]); // prettier-ignore
        ctx.fillStyle = SHIP;
        ctx.fill();
      }
      poly(ctx, mirror([[15, 0], [4, 3.6], [-3, 0]])); // prettier-ignore
      ctx.fillStyle = '#fff';
      ctx.fill();
    });
    this.shipFlash = whiten(this.ship);
    this.hostile = bake(20, (ctx) => {
      ctx.shadowColor = HOT;
      ctx.shadowBlur = 14;
      ctx.fillStyle = HOT;
      poly(ctx, [[9, 0], [0, 9], [-9, 0], [0, -9]]); // prettier-ignore
      ctx.fill();
      ctx.shadowBlur = 0;
      ctx.lineWidth = 2;
      ctx.strokeStyle = '#ffd0d6';
      ctx.stroke();
      ctx.fillStyle = '#fff';
      ctx.fillRect(-2.5, -2.5, 5, 5);
    });
    this.loot = bake(16, (ctx) => {
      ctx.shadowColor = LOOT;
      ctx.shadowBlur = 10;
      ctx.fillStyle = LOOT;
      ctx.fillRect(-4.5, -4.5, 9, 9);
      ctx.shadowBlur = 0;
      ctx.fillStyle = '#5a4600';
      ctx.fillRect(-1.5, -1.5, 3, 3);
    });
    for (const kind of Object.keys(SHAPES) as EnemyKind[]) {
      for (const elite of [false, true]) {
        const half = Math.ceil((ENEMIES[kind].radius + 14) * 1.35);
        const normal = bake(half, (ctx) => {
          if (elite) ctx.scale(1.25, 1.25);
          ctx.shadowColor = elite ? EMBER : HOT;
          ctx.shadowBlur = 10;
          SHAPES[kind](ctx, elite ? EMBER : HOT);
        });
        this.enemies.set(`${kind}${elite}`, { normal, flash: whiten(normal), half });
      }
    }
  }

  enemy(kind: EnemyKind, elite: boolean): EnemySprite {
    return this.enemies.get(`${kind}${elite}`)!;
  }
}

/** Draws a baked sprite centred on a point, in world units. */
export function stamp(
  ctx: Ctx,
  image: HTMLCanvasElement,
  x: number,
  y: number,
  angle = 0,
  scale = 1,
): void {
  const w = (image.width / RESOLUTION) * scale;
  const h = (image.height / RESOLUTION) * scale;
  if (angle === 0) {
    ctx.drawImage(image, x - w / 2, y - h / 2, w, h);
    return;
  }
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);
  ctx.drawImage(image, -w / 2, -h / 2, w, h);
  ctx.restore();
}
