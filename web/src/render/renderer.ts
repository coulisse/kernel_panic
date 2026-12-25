import { clamp, lerp, TAU } from '../core/math';
import { Rng } from '../core/rng';
import { laserLength } from '../sim/enemies';
import type { Enemy } from '../sim/entities';
import { ENEMIES, INCOMING_TIME, LASER_TIME, LASER_WIDTH } from '../sim/entities';
import type { GameEvent } from '../sim/events';
import type { Game } from '../sim/game';
import { GATE_RADIUS } from '../sim/game';
import type { World } from '../sim/world/types';
import { Board, radarImage } from './board';
import { Effects } from './fx';
import type { Palette } from './palette';
import { alpha, EMBER, GATE, HOT, INK, LOOT, PALETTES, SHIP } from './palette';
import { pixelText, textWidth } from './pixels';
import { Sprites, stamp } from './sprites';

/** The view shows about this many square units on every screen, so no device sees further. */
const VIEW_AREA = 1180 * 680;
const DENSITY = [1, 0.6, 0.35];
const MAX_DPR = [2, 1.5, 1];

export interface StickView {
  x: number;
  y: number;
  dx: number;
  dy: number;
  radius: number;
}

interface Banner {
  text: string;
  sub: string;
  color: string;
  life: number;
  span: number;
}

export class Renderer {
  readonly fx = new Effects();
  /** 0 is the best picture; it rises by itself when frames take too long. */
  quality = 0;
  private readonly ctx: CanvasRenderingContext2D;
  private readonly sprites = new Sprites();
  private readonly rain: { x: number; y: number; z: number; bits: string }[] = [];
  private world: World | null = null;
  private board: Board | null = null;
  private radar: HTMLCanvasElement | null = null;
  private palette: Palette = PALETTES.curves;
  private banner: Banner | null = null;
  private camX = 0;
  private camY = 0;
  private scale = 1;
  private dpr = 1;
  private time = 0;
  private slowFor = 0;

  constructor(readonly canvas: HTMLCanvasElement) {
    this.ctx = canvas.getContext('2d', { alpha: false })!;
    const rng = new Rng(0xb175);
    for (let i = 0; i < 46; i++) {
      const bits = Array.from({ length: rng.int(4, 9) }, () => rng.pick(['0', '1'])).join('');
      this.rain.push({ x: rng.next(), y: rng.next(), z: rng.range(0.25, 0.6), bits });
    }
    this.resize();
  }

  resize(): void {
    this.dpr = Math.min(window.devicePixelRatio || 1, MAX_DPR[this.quality]!);
    const w = Math.max(1, Math.round(this.canvas.clientWidth * this.dpr));
    const h = Math.max(1, Math.round(this.canvas.clientHeight * this.dpr));
    if (this.canvas.width !== w) this.canvas.width = w;
    if (this.canvas.height !== h) this.canvas.height = h;
    this.scale = Math.sqrt((w * h) / VIEW_AREA);
  }

  setWorld(world: World): void {
    this.world = world;
    this.board = new Board(world);
    this.palette = this.board.palette;
    this.radar = radarImage(world);
    this.fx.clear();
    this.camX = world.spawn.x;
    this.camY = world.spawn.y;
  }

  get worldName(): string {
    return this.palette.name;
  }

  announce(text: string, sub: string, color = INK, span = 1.8): void {
    this.banner = { text, sub, color, life: span, span };
  }

  handle(event: GameEvent): void {
    this.fx.handle(event);
    if (event.type === 'level-start') {
      this.announce(`LEVEL ${event.level}`, this.worldName, this.palette.edge, 2.2);
    } else if (event.type === 'gate-open') {
      this.announce('GATE OPEN', 'LEAVE NOW OR STAY FOR MORE', GATE);
    } else if (event.type === 'bonus') {
      this.announce(`BONUS X${event.bonus.toFixed(2)}`, 'THE WAVES GROW TOO', LOOT, 1.2);
    } else if (event.type === 'enrage') {
      this.announce('SYSTEM ALERT', 'ALL PROCESSES OVERCLOCKED', HOT);
    }
  }

  /** `frame` is real time, for effects; `alphaTick` places bodies between two ticks. */
  draw(game: Game, frame: number, alphaTick: number, paused: boolean, stick: StickView | null) {
    this.adapt(frame);
    const dt = paused ? 0 : Math.min(frame, 0.05);
    this.time += dt;
    this.fx.density = DENSITY[this.quality]!;
    this.fx.update(dt);
    const { ctx, canvas } = this;
    const w = canvas.width;
    const h = canvas.height;
    const mix = game.freeze > 0 ? 1 : alphaTick;
    const p = game.player;
    const px = lerp(p.px, p.x, mix);
    const py = lerp(p.py, p.y, mix);
    const follow = 1 - Math.exp(-6 * dt);
    if (game.world) {
      this.camX += (px + p.vx * 0.3 - this.camX) * follow;
      this.camY += (py + p.vy * 0.3 - this.camY) * follow;
    } else if (this.world) {
      // Behind the title screen the camera wanders over the first map.
      const half = this.world.spec.size / 2;
      this.camX = half + Math.sin(this.time * 0.05) * half * 0.6;
      this.camY = half + Math.cos(this.time * 0.07) * half * 0.6;
    }
    const shake = this.fx.offset;
    const s = this.scale;
    if (this.world) {
      this.camX = keepInside(this.camX, w / 2 / s, this.world.spec.size);
      this.camY = keepInside(this.camY, h / 2 / s, this.world.spec.size);
    }
    const camX = this.camX + shake.x;
    const camY = this.camY + shake.y;
    const view = { x: camX - w / 2 / s, y: camY - h / 2 / s, w: w / s, h: h / s };

    ctx.setTransform(1, 0, 0, 1, 0, 0);
    this.drawVoid(view, w, h);
    if (this.world && this.board) {
      ctx.setTransform(s, 0, 0, s, w / 2 - camX * s, h / 2 - camY * s);
      this.board.draw(ctx, view, s);
      if (game.world) this.drawGate(game);
      this.drawIncoming(game);
      this.drawPickups(game, mix);
      for (const e of game.enemies) this.drawTelegraph(e, mix);
      for (const e of game.enemies) this.drawEnemy(e, mix);
      if (game.phase === 'playing' || game.phase === 'warping') this.drawShip(game, px, py);
      this.drawBullets(game, mix);
      this.fx.draw(ctx);
    }
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    this.fx.drawScreen(ctx, w, h);
    if (this.world && game.phase === 'playing') {
      this.drawPointers(game, view, w, h);
      this.drawRadar(game, w);
    }
    if (game.phase === 'playing') this.drawBanner(dt, w, h);
    if (stick) this.drawStick(stick);
  }

  /** Lowers resolution and debris after a second of slow frames, never the other way round. */
  private adapt(frame: number): void {
    // Very long frames are tab switches or level loads, not a slow device.
    if (frame > 0.25) return;
    this.slowFor = frame > 0.0235 ? this.slowFor + frame : Math.max(0, this.slowFor - frame * 0.5);
    if (this.slowFor < 1.2 || this.quality >= 2) return;
    this.quality++;
    this.slowFor = 0;
    this.resize();
  }

  private drawVoid(view: { x: number; y: number }, w: number, h: number): void {
    const { ctx, palette, scale: s } = this;
    const g = ctx.createRadialGradient(w / 2, h / 2, 0, w / 2, h / 2, Math.max(w, h) * 0.65);
    g.addColorStop(0, palette.void[0]);
    g.addColorStop(1, palette.void[1]);
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, w, h);

    ctx.fillStyle = palette.dots;
    for (const r of this.rain) {
      const px = 2.2 * r.z * s;
      const spanY = h + 200 * s;
      const x = mod(r.x * w - view.x * r.z * s, w);
      const y = mod(r.y * spanY - view.y * r.z * s + this.time * 60 * r.z * s, spanY) - 200 * s;
      for (let i = 0; i < r.bits.length; i++) pixelText(ctx, r.bits[i]!, x, y + i * px * 9, px);
    }

    const gap = 64;
    const dot = Math.max(1.5, 2.6 * s);
    const x0 = Math.floor(view.x / gap) * gap;
    const y0 = Math.floor(view.y / gap) * gap;
    ctx.beginPath();
    for (let y = (y0 - view.y) * s; y < h; y += gap * s) {
      for (let x = (x0 - view.x) * s; x < w; x += gap * s) ctx.rect(x, y, dot, dot);
    }
    ctx.fill();
  }

  /** The exit is an AND gate: visible from the start, lit only when the condition is met. */
  private drawGate(game: Game): void {
    const { ctx } = this;
    const world = this.world!;
    const { x, y } = world.gate;
    const open = game.gate !== null;
    const color = open ? GATE : this.palette.trace;
    ctx.save();
    ctx.translate(x, y);
    if (open) {
      ctx.globalCompositeOperation = 'lighter';
      const g = ctx.createRadialGradient(0, 0, 4, 0, 0, 120);
      g.addColorStop(0, alpha(GATE, 0.5));
      g.addColorStop(1, alpha(GATE, 0));
      ctx.fillStyle = g;
      ctx.fillRect(-120, -120, 240, 240);
      ctx.globalCompositeOperation = 'source-over';
      for (let i = 0; i < 3; i++) {
        const t = mod(this.time * 0.7 + i / 3, 1);
        ctx.globalAlpha = t * 0.8;
        ctx.strokeStyle = GATE;
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.arc(0, 0, 100 - 60 * t, 0, TAU);
        ctx.stroke();
      }
      ctx.globalAlpha = 1;
    }
    ctx.strokeStyle = color;
    ctx.lineWidth = 3;
    ctx.setLineDash([14, 8]);
    ctx.lineDashOffset = -this.time * (open ? 50 : 8);
    ctx.beginPath();
    ctx.arc(0, 0, GATE_RADIUS, 0, TAU);
    ctx.stroke();
    ctx.setLineDash([]);
    if (!open) {
      ctx.strokeStyle = GATE;
      ctx.lineWidth = 4;
      ctx.beginPath();
      ctx.arc(0, 0, GATE_RADIUS + 9, -Math.PI / 2, -Math.PI / 2 + TAU * game.director.charge);
      ctx.stroke();
    }
    ctx.beginPath();
    ctx.moveTo(-15, -16);
    ctx.lineTo(0, -16);
    ctx.arc(0, 0, 16, -Math.PI / 2, Math.PI / 2);
    ctx.lineTo(-15, 16);
    ctx.closePath();
    ctx.moveTo(-28, -8);
    ctx.lineTo(-15, -8);
    ctx.moveTo(-28, 8);
    ctx.lineTo(-15, 8);
    ctx.moveTo(16, 0);
    ctx.lineTo(29, 0);
    ctx.strokeStyle = open ? '#ffffff' : color;
    ctx.lineWidth = 3;
    ctx.stroke();
    ctx.restore();
  }

  private drawIncoming(game: Game): void {
    const { ctx } = this;
    for (const m of game.incoming) {
      const t = 1 - m.timer / INCOMING_TIME;
      const color = m.elite ? EMBER : HOT;
      const r = ENEMIES[m.kind].radius * (m.elite ? 1.25 : 1) + 6;
      const reach = r + 34 * (1 - t);
      ctx.strokeStyle = color;
      ctx.globalAlpha = 0.45 + 0.55 * t;
      ctx.lineWidth = 2.5;
      ctx.beginPath();
      for (let i = 0; i < 4; i++) {
        const sx = i % 2 === 0 ? -1 : 1;
        const sy = i < 2 ? -1 : 1;
        ctx.moveTo(m.x + sx * reach, m.y + sy * (reach - 10));
        ctx.lineTo(m.x + sx * reach, m.y + sy * reach);
        ctx.lineTo(m.x + sx * (reach - 10), m.y + sy * reach);
      }
      ctx.stroke();
      ctx.globalAlpha = 0.25 * t;
      ctx.fillStyle = color;
      ctx.beginPath();
      ctx.arc(m.x, m.y, r * t, 0, TAU);
      ctx.fill();
      ctx.globalAlpha = 1;
    }
  }

  private drawPickups(game: Game, mix: number): void {
    const { ctx, sprites } = this;
    for (const item of game.pickups) {
      // Blinking is the warning that a piece of data is about to be lost.
      if (item.life < 2.5 && Math.floor(item.life * 8) % 2 === 0) continue;
      const x = lerp(item.px, item.x, mix);
      const y = lerp(item.py, item.y, mix);
      stamp(ctx, sprites.loot, x, y, this.time * 2.5 + x);
    }
  }

  /** Every attack shows where it will land before it does. */
  private drawTelegraph(e: Enemy, mix: number): void {
    const { ctx } = this;
    const x = lerp(e.px, e.x, mix);
    const y = lerp(e.py, e.y, mix);
    if (e.mode === 'windup') {
      const t = clamp(1 - e.timer / ENEMIES[e.kind].windup, 0, 1);
      const locked = t > 0.6;
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(e.aim);
      ctx.strokeStyle = locked ? '#ffffff' : HOT;
      ctx.fillStyle = HOT;
      if (e.kind === 'dart') {
        ctx.globalAlpha = 0.14 + 0.2 * t;
        ctx.fillRect(0, -e.radius, 380 * t, e.radius * 2);
        ctx.globalAlpha = 0.8;
        ctx.lineWidth = 2;
        ctx.beginPath();
        for (let d = 40; d < 380 * t; d += 46) {
          ctx.moveTo(d - 8, -9);
          ctx.lineTo(d, 0);
          ctx.lineTo(d - 8, 9);
        }
        ctx.stroke();
      } else if (e.kind === 'turret') {
        const length = laserLength(this.world!, e);
        ctx.globalAlpha = 0.12 + 0.12 * t;
        ctx.fillRect(0, -LASER_WIDTH, length, LASER_WIDTH * 2);
        ctx.globalAlpha = 0.9;
        ctx.lineWidth = locked ? 2.5 : 1.2;
        ctx.beginPath();
        ctx.moveTo(26, 0);
        ctx.lineTo(length, 0);
        ctx.stroke();
      } else {
        const wide = e.kind === 'spinner' ? Math.PI : e.elite ? 0.8 : 0.45;
        ctx.globalAlpha = 0.1 + 0.22 * t;
        ctx.beginPath();
        ctx.moveTo(0, 0);
        ctx.arc(0, 0, e.radius + 70 * t, -wide, wide);
        ctx.fill();
        ctx.globalAlpha = 0.9;
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.arc(0, 0, e.radius + 70 * t, -wide, wide);
        ctx.stroke();
      }
      ctx.restore();
    } else if (e.mode === 'attack' && e.kind === 'turret') {
      const length = laserLength(this.world!, e);
      const t = clamp(e.timer / LASER_TIME, 0, 1);
      ctx.save();
      ctx.translate(x, y);
      ctx.rotate(e.aim);
      ctx.fillStyle = alpha(HOT, 0.35);
      ctx.fillRect(20, -LASER_WIDTH * 1.9, length - 20, LASER_WIDTH * 3.8);
      ctx.fillStyle = HOT;
      ctx.fillRect(20, -LASER_WIDTH * (0.5 + t * 0.5), length - 20, LASER_WIDTH * (1 + t));
      ctx.fillStyle = '#fff';
      ctx.fillRect(20, -LASER_WIDTH * 0.35, length - 20, LASER_WIDTH * 0.7);
      ctx.restore();
    }
  }

  private drawEnemy(e: Enemy, mix: number): void {
    const { ctx, sprites } = this;
    const x = lerp(e.px, e.x, mix);
    const y = lerp(e.py, e.y, mix);
    const sprite = sprites.enemy(e.kind, e.elite);
    const angle = e.kind === 'turret' && e.mode !== 'move' ? e.aim : e.angle;
    const spin = e.kind === 'spinner' ? this.time * (e.mode === 'attack' ? 0 : 1.2) : 0;
    const grow = Math.min(1, 0.4 + e.age * 5) * (e.mode === 'windup' ? 1.08 : 1);
    stamp(ctx, e.hitAge < 0.07 ? sprite.flash : sprite.normal, x, y, angle + spin, grow);
    if (e.elite || e.health < e.maxHealth) {
      const w = e.radius * 1.7;
      ctx.fillStyle = 'rgba(0,0,0,0.65)';
      ctx.fillRect(x - w / 2 - 1, y - e.radius - 15, w + 2, 5);
      ctx.fillStyle = e.elite ? EMBER : HOT;
      ctx.fillRect(x - w / 2, y - e.radius - 14, w * clamp(e.health / e.maxHealth, 0, 1), 3);
    }
  }

  private drawShip(game: Game, x: number, y: number): void {
    const { ctx, sprites } = this;
    const p = game.player;
    const shrink = 1 - game.warpProgress;
    ctx.save();
    ctx.translate(x, y);
    ctx.rotate(p.angle);
    ctx.scale(shrink, shrink);
    if (p.thrust > 0.05) {
      const length = (20 + 16 * Math.abs(Math.sin(this.time * 47))) * p.thrust;
      ctx.fillStyle = alpha(SHIP, 0.55);
      ctx.beginPath();
      ctx.moveTo(-11, -8);
      ctx.lineTo(-14 - length, 0);
      ctx.lineTo(-11, 8);
      ctx.fill();
      ctx.fillStyle = '#fff';
      ctx.beginPath();
      ctx.moveTo(-11, -4);
      ctx.lineTo(-12 - length * 0.55, 0);
      ctx.lineTo(-11, 4);
      ctx.fill();
    }
    const hit = p.sinceHit < 0.08 && game.time > 0.2;
    const blink = p.invulnerable > 0 && Math.floor(this.time * 14) % 2 === 0;
    ctx.globalAlpha = blink && !hit ? 0.45 : 1;
    stamp(ctx, hit ? sprites.shipFlash : sprites.ship, 0, 0);
    ctx.restore();
    const shield = p.shield / game.stats.maxShield;
    if (shield > 0.02 && shrink === 1) {
      const recent = Math.max(0, 1 - p.sinceHit * 2.5);
      ctx.strokeStyle = SHIP;
      ctx.globalAlpha = 0.16 + 0.24 * shield + 0.5 * recent;
      ctx.lineWidth = 1.5 + 2.5 * recent;
      ctx.beginPath();
      ctx.arc(x, y, 31, p.angle - Math.PI * shield, p.angle + Math.PI * shield);
      ctx.stroke();
      ctx.globalAlpha = 1;
    }
  }

  private drawBullets(game: Game, mix: number): void {
    const { ctx, sprites } = this;
    for (const b of game.bullets) {
      const x = lerp(b.px, b.x, mix);
      const y = lerp(b.py, b.y, mix);
      if (b.hostile) stamp(ctx, sprites.hostile, x, y, this.time * 6);
      else stamp(ctx, sprites.shot, x, y, Math.atan2(b.vy, b.vx));
    }
  }

  /** Arrows on the screen border: the gate, and enemies close enough to matter. */
  private drawPointers(game: Game, view: { x: number; y: number }, w: number, h: number): void {
    const s = this.scale;
    const point = (x: number, y: number, color: string, size: number): void => {
      const sx = (x - view.x) * s;
      const sy = (y - view.y) * s;
      if (sx > 0 && sy > 0 && sx < w && sy < h) return;
      const { ctx } = this;
      const pad = 30 * s;
      const a = Math.atan2(sy - h / 2, sx - w / 2);
      const k = Math.min(
        (w / 2 - pad) / Math.max(1e-6, Math.abs(Math.cos(a))),
        (h / 2 - pad) / Math.max(1e-6, Math.abs(Math.sin(a))),
      );
      ctx.save();
      ctx.translate(w / 2 + Math.cos(a) * k, h / 2 + Math.sin(a) * k);
      ctx.rotate(a);
      ctx.fillStyle = color;
      ctx.beginPath();
      ctx.moveTo(size * s, 0);
      ctx.lineTo(-size * 0.7 * s, -size * 0.8 * s);
      ctx.lineTo(-size * 0.3 * s, 0);
      ctx.lineTo(-size * 0.7 * s, size * 0.8 * s);
      ctx.fill();
      ctx.restore();
    };
    for (const e of game.enemies) {
      const d = Math.hypot(e.x - game.player.x, e.y - game.player.y);
      if (d < 1000) point(e.x, e.y, alpha(e.elite ? EMBER : HOT, clamp(1.35 - d / 900, 0.3, 1)), 9);
    }
    if (game.gate) point(game.gate.x, game.gate.y, GATE, 17 + 3 * Math.sin(this.time * 7));
  }

  private drawRadar(game: Game, w: number): void {
    if (!this.radar) return;
    const { ctx, dpr } = this;
    const side = Math.round(Math.min(w * 0.24, 124 * dpr));
    const x = w - side - 12 * dpr;
    const y = 12 * dpr;
    const k = side / this.world!.spec.size;
    ctx.globalAlpha = 0.75;
    ctx.fillStyle = '#02060a';
    ctx.fillRect(x, y, side, side);
    ctx.drawImage(this.radar, x, y, side, side);
    ctx.globalAlpha = 1;
    const dot = (px: number, py: number, r: number, color: string): void => {
      ctx.fillStyle = color;
      ctx.fillRect(x + px * k - r * dpr, y + py * k - r * dpr, r * 2 * dpr, r * 2 * dpr);
    };
    for (const e of game.enemies) dot(e.x, e.y, 1.5, HOT);
    const g = this.world!.gate;
    dot(g.x, g.y, game.gate ? 3 + Math.sin(this.time * 7) : 2, game.gate ? GATE : '#8aa');
    dot(game.player.x, game.player.y, 2.2, '#fff');
  }

  private drawBanner(dt: number, w: number, h: number): void {
    const b = this.banner;
    if (!b) return;
    b.life -= dt;
    if (b.life <= 0) {
      this.banner = null;
      return;
    }
    const { ctx } = this;
    const enter = clamp((b.span - b.life) / 0.18, 0, 1);
    const leave = clamp(b.life / 0.3, 0, 1);
    const px = Math.min((w * 0.8) / textWidth(b.text, 1), 7 * this.scale);
    const small = Math.min((w * 0.8) / textWidth(b.sub, 1), 2.4 * this.scale);
    const y = h * 0.2;
    ctx.globalAlpha = Math.min(enter, leave);
    ctx.fillStyle = alpha(b.color, 0.12);
    const bar = (px * 7 + small * 7 + 34 * this.scale) * enter;
    ctx.fillRect(0, y - 14 * this.scale, w, bar);
    ctx.fillStyle = b.color;
    pixelText(ctx, b.text, (w - textWidth(b.text, px)) / 2, y, px);
    ctx.fillStyle = INK;
    pixelText(ctx, b.sub, (w - textWidth(b.sub, small)) / 2, y + px * 7 + 10 * this.scale, small);
    ctx.globalAlpha = 1;
  }

  private drawStick(stick: StickView): void {
    const { ctx, dpr } = this;
    ctx.lineWidth = 2 * dpr;
    ctx.strokeStyle = alpha(SHIP, 0.35);
    ctx.beginPath();
    ctx.arc(stick.x * dpr, stick.y * dpr, stick.radius * dpr, 0, TAU);
    ctx.stroke();
    ctx.fillStyle = alpha(SHIP, 0.45);
    ctx.beginPath();
    ctx.arc((stick.x + stick.dx) * dpr, (stick.y + stick.dy) * dpr, 22 * dpr, 0, TAU);
    ctx.fill();
  }
}

/** Limits how much of the solid border around the map is shown. */
function keepInside(v: number, half: number, size: number): number {
  const margin = 110;
  return size + 2 * margin <= half * 2 ? size / 2 : clamp(v, half - margin, size - half + margin);
}

const mod = (v: number, m: number): number => ((v % m) + m) % m;
