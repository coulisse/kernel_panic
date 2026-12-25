import type { Vec } from '../core/math';

export type EnemyKind = 'drone' | 'dart' | 'spammer' | 'forker' | 'shard' | 'spinner' | 'turret';

interface EnemyDef {
  health: number;
  speed: number;
  accel: number;
  radius: number;
  /** Damage on contact. */
  touch: number;
  /** Data dropped, before multipliers. */
  value: number;
  /** Threat points. */
  cost: number;
  /** First level where it appears: never two new kinds at once. */
  from: number;
  weight: number;
  /** Seconds of visible warning before the attack. */
  windup: number;
  cooldown: number;
  range: number;
}

export const ENEMIES: Record<EnemyKind, EnemyDef> = {
  // prettier-ignore
  drone:   { health: 20, speed: 185, accel: 620, radius: 16, touch: 14, value: 1, cost: 1, from: 1, weight: 5, windup: 0, cooldown: 0, range: 0 },
  // prettier-ignore
  dart:    { health: 16, speed: 150, accel: 500, radius: 14, touch: 20, value: 2, cost: 2, from: 2, weight: 3, windup: 0.6, cooldown: 1.6, range: 400 },
  // prettier-ignore
  spammer: { health: 34, speed: 125, accel: 380, radius: 18, touch: 12, value: 3, cost: 3, from: 4, weight: 3, windup: 0.5, cooldown: 1.7, range: 520 },
  // prettier-ignore
  forker:  { health: 46, speed: 130, accel: 380, radius: 22, touch: 18, value: 3, cost: 3, from: 7, weight: 2, windup: 0, cooldown: 0, range: 0 },
  // prettier-ignore
  shard:   { health: 8, speed: 250, accel: 800, radius: 11, touch: 9, value: 1, cost: 0, from: 99, weight: 0, windup: 0, cooldown: 0, range: 0 },
  // prettier-ignore
  spinner: { health: 64, speed: 70, accel: 220, radius: 24, touch: 20, value: 5, cost: 5, from: 9, weight: 2, windup: 0.7, cooldown: 2.6, range: 560 },
  // prettier-ignore
  turret:  { health: 52, speed: 0, accel: 0, radius: 18, touch: 14, value: 4, cost: 4, from: 5, weight: 2, windup: 1.05, cooldown: 2.2, range: 640 },
};

/** `px`/`py` hold the previous tick, for interpolated drawing. */
interface Body extends Vec {
  px: number;
  py: number;
  vx: number;
  vy: number;
}

export type EnemyMode = 'move' | 'windup' | 'attack';

export interface Enemy extends Body {
  id: number;
  kind: EnemyKind;
  elite: boolean;
  angle: number;
  radius: number;
  health: number;
  maxHealth: number;
  mode: EnemyMode;
  /** Seconds left in the current mode, or before the next attack. */
  timer: number;
  /** Direction locked when the attack is announced. */
  aim: number;
  burst: number;
  /** Seconds since the last hit taken, for the white flash. */
  hitAge: number;
  age: number;
}

export interface Bullet extends Body {
  hostile: boolean;
  damage: number;
  radius: number;
  life: number;
  pierce: number;
  /** Enemies already hit, so a piercing shot hurts each of them once. */
  hit: number[];
  grazed: boolean;
}

export interface Pickup extends Body {
  value: number;
  life: number;
}

/** An enemy about to appear. Its mark is visible for the whole countdown. */
export interface Incoming extends Vec {
  kind: EnemyKind;
  elite: boolean;
  angle: number;
  timer: number;
}

export interface Player extends Body {
  angle: number;
  speed: number;
  thrust: number;
  health: number;
  shield: number;
  sinceHit: number;
  invulnerable: number;
  reload: number;
  burstReload: number;
  graceBounce: number;
}

export const INCOMING_TIME = 0.9;
export const SHIP_RADIUS = 18;
/** Bullets test a smaller circle than walls do: near misses should look and feel like misses. */
export const SHIP_HITBOX = 12;
export const LASER_TIME = 0.3;
export const LASER_WIDTH = 9;
