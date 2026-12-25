import { clamp, sweep, TAU } from '../core/math';
import { Rng } from '../core/rng';
import type { GameEvent } from '../sim/events';
import type { EnemyKind } from '../sim/entities';
import { alpha, EMBER, GATE, HOT, INK, LOOT, SHIP } from './palette';
import type { Ctx } from './pixels';
import { pixelText, textWidth } from './pixels';

interface Particle {
  x: number;
  y: number;
  vx: number;
  vy: number;
  size: number;
  life: number;
  span: number;
  color: string;
  /** Some debris of a dead process is literally ones and zeros. */
  glyph: string;
}

interface Ring {
  x: number;
  y: number;
  from: number;
  to: number;
  life: number;
  span: number;
  color: string;
}

interface Label {
  text: string;
  x: number;
  y: number;
  life: number;
  px: number;
  color: string;
}

const SIZE: Partial<Record<EnemyKind, number>> = { spinner: 1.6, forker: 1.35, shard: 0.5 };

/** Short-lived pictures triggered by events. Nothing here can influence the simulation. */
export class Effects {
  shakeScale = 1;
  /** 0..1, how much of the debris to draw; lowered on slow devices. */
  density = 1;
  hurtFlash = 0;
  glitch = 0;
  private trauma = 0;
  private time = 0;
  private readonly rng = new Rng(0xfeed);
  private particles: Particle[] = [];
  private rings: Ring[] = [];
  private labels: Label[] = [];

  clear(): void {
    this.particles = [];
    this.rings = [];
    this.labels = [];
    this.trauma = this.hurtFlash = this.glitch = 0;
  }

  handle(e: GameEvent): void {
    switch (e.type) {
      case 'shot':
        this.burst(e.x, e.y, SHIP, 2, 130, 0.12, e.angle, 0.7);
        break;
      case 'spark':
        this.burst(e.x, e.y, e.hostile ? HOT : SHIP, 4, 190, 0.22, e.angle, 1.1);
        break;
      case 'hit':
        this.burst(e.x, e.y, INK, 4, 240, 0.2, e.angle + Math.PI, 1);
        break;
      case 'kill': {
        const s = (SIZE[e.kind] ?? 1) * (e.elite ? 1.5 : 1);
        const color = e.elite ? EMBER : HOT;
        this.burst(e.x, e.y, color, 16 * s, 330 * Math.sqrt(s), 0.65, 0, Math.PI, true);
        this.burst(e.x, e.y, INK, 6 * s, 200, 0.3, 0, Math.PI);
        this.ring(e.x, e.y, 10, 85 * s, 0.34, color);
        this.ring(e.x, e.y, 4, 34 * s, 0.14, '#ffffff');
        this.shake(0.16 * s);
        if (e.combo > 1) this.label(`X${e.combo}`, e.x, e.y - 26, 2 + e.combo * 0.18, INK);
        break;
      }
      case 'bounce': {
        const n = 4 + 10 * e.force;
        this.burst(e.x, e.y, INK, n, 90 + 220 * e.force, 0.3, Math.atan2(e.ny, e.nx), 1.2);
        this.shake(0.18 * e.force);
        break;
      }
      case 'hurt':
        this.burst(e.x, e.y, e.hull ? HOT : SHIP, 14, 300, 0.4, e.angle, 1.4);
        this.ring(e.x, e.y, 14, 70, 0.25, e.hull ? HOT : SHIP);
        this.shake(e.hull ? 0.55 : 0.35);
        this.hurtFlash = e.hull ? 1 : 0.45;
        if (e.hull) this.glitch = 0.22;
        break;
      case 'graze':
        this.burst(e.x, e.y, INK, 2, 80, 0.2, 0, Math.PI);
        break;
      case 'pickup':
        this.burst(e.x, e.y, LOOT, 3, 90, 0.25, 0, Math.PI);
        break;
      case 'laser':
        this.shake(0.12);
        break;
      case 'gate-open':
        this.ring(e.x, e.y, 20, 420, 0.9, GATE);
        this.ring(e.x, e.y, 10, 260, 0.7, GATE);
        break;
      case 'gate-enter':
        this.burst(e.x, e.y, GATE, 34, 420, 0.7, 0, Math.PI, true);
        this.ring(e.x, e.y, 20, 300, 0.5, GATE);
        this.shake(0.3);
        break;
      case 'enrage':
        this.shake(0.5);
        this.glitch = 0.3;
        break;
      case 'dead':
        this.burst(e.x, e.y, SHIP, 40, 380, 1.1, 0, Math.PI, true);
        this.burst(e.x, e.y, HOT, 26, 260, 0.9, 0, Math.PI, true);
        this.ring(e.x, e.y, 10, 240, 0.7, INK);
        this.shake(1);
        this.glitch = 0.6;
        break;
      default:
        break;
    }
  }

  shake(amount: number): void {
    this.trauma = Math.min(1, this.trauma + amount);
  }

  get offset(): { x: number; y: number } {
    // Squaring keeps small bumps subtle and big ones violent.
    const strength = this.trauma * this.trauma * 26 * this.shakeScale;
    return {
      x: Math.sin(this.time * 71) * strength,
      y: Math.sin(this.time * 93 + 2) * strength,
    };
  }

  private burst(
    x: number,
    y: number,
    color: string,
    count: number,
    speed: number,
    span: number,
    angle: number,
    spread: number,
    digits = false,
  ): void {
    const n = Math.round(count * this.density);
    for (let i = 0; i < n && this.particles.length < 700; i++) {
      const a = angle + this.rng.range(-spread, spread);
      const v = speed * this.rng.range(0.25, 1);
      const life = span * this.rng.range(0.6, 1.2);
      this.particles.push({
        x,
        y,
        vx: Math.cos(a) * v,
        vy: Math.sin(a) * v,
        size: this.rng.range(2, 5),
        life,
        span: life,
        color,
        glyph: digits && this.rng.chance(0.35) ? this.rng.pick(['0', '1']) : '',
      });
    }
  }

  private ring(x: number, y: number, from: number, to: number, span: number, color: string): void {
    this.rings.push({ x, y, from, to, life: span, span, color });
  }

  label(text: string, x: number, y: number, px: number, color: string): void {
    this.labels.push({ text, x, y, life: 0.7, px, color });
  }

  update(dt: number): void {
    this.time += dt;
    this.trauma = Math.max(0, this.trauma - dt * 1.9);
    this.hurtFlash = Math.max(0, this.hurtFlash - dt * 2.6);
    this.glitch = Math.max(0, this.glitch - dt);
    const drag = Math.exp(-3.2 * dt);
    for (const p of this.particles) {
      p.life -= dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vx *= drag;
      p.vy *= drag;
    }
    for (const r of this.rings) r.life -= dt;
    for (const l of this.labels) {
      l.life -= dt;
      l.y -= 42 * dt;
    }
    sweep(this.particles, (p) => p.life <= 0);
    sweep(this.rings, (r) => r.life <= 0);
    sweep(this.labels, (l) => l.life <= 0);
  }

  draw(ctx: Ctx): void {
    for (const p of this.particles) {
      const t = clamp(p.life / p.span, 0, 1);
      ctx.globalAlpha = Math.min(1, t * 1.6);
      ctx.fillStyle = p.color;
      const s = p.size * (0.4 + 0.6 * t);
      if (p.glyph) pixelText(ctx, p.glyph, p.x - 4, p.y - 5, 1.5);
      else ctx.fillRect(p.x - s / 2, p.y - s / 2, s, s);
    }
    for (const r of this.rings) {
      const t = 1 - r.life / r.span;
      ctx.globalAlpha = 1 - t;
      ctx.strokeStyle = r.color;
      ctx.lineWidth = 7 * (1 - t) + 1;
      ctx.beginPath();
      ctx.arc(r.x, r.y, r.from + (r.to - r.from) * (1 - (1 - t) ** 3), 0, TAU);
      ctx.stroke();
    }
    for (const l of this.labels) {
      ctx.globalAlpha = Math.min(1, l.life * 3);
      ctx.fillStyle = l.color;
      pixelText(ctx, l.text, l.x - textWidth(l.text, l.px) / 2, l.y, l.px);
    }
    ctx.globalAlpha = 1;
  }

  /** Covers the finished frame: damage tint and torn scanlines. Uses device pixels. */
  drawScreen(ctx: CanvasRenderingContext2D, w: number, h: number): void {
    if (this.glitch > 0 && this.shakeScale > 0) {
      for (let i = 0; i < 7; i++) {
        const y = Math.floor(this.rng.range(0, h * 0.94));
        const strip = Math.floor(this.rng.range(h * 0.01, h * 0.05));
        const shift = this.rng.range(-0.035, 0.035) * w * Math.min(1, this.glitch * 4);
        ctx.drawImage(ctx.canvas, 0, y, w, strip, shift, y, w, strip);
      }
    }
    if (this.hurtFlash > 0) {
      const g = ctx.createRadialGradient(
        w / 2,
        h / 2,
        Math.min(w, h) * 0.3,
        w / 2,
        h / 2,
        Math.max(w, h) * 0.7,
      );
      g.addColorStop(0, alpha(HOT, 0));
      g.addColorStop(1, alpha(HOT, 0.55 * this.hurtFlash));
      ctx.fillStyle = g;
      ctx.fillRect(0, 0, w, h);
    }
  }
}
