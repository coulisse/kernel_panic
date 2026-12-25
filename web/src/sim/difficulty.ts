import { clamp, lerp } from '../core/math';
import { mixSeed, Rng } from '../core/rng';
import type { WorldSpec } from './world/types';
import { WORLD_KINDS } from './world/types';

export const MAX_LEVEL = 20;

export interface LevelRules {
  level: number;
  /** Threat points spawned before the gate must open. */
  budget: number;
  /** Threat points of a single wave. */
  wave: number;
  /** Seconds before the next wave comes even if the current one is alive. */
  waveGap: number;
  maxAlive: number;
  enemyHealth: number;
  enemyDamage: number;
  /** Multiplies movement and attack rate. */
  enemySpeed: number;
  bulletSpeed: number;
  eliteChance: number;
}

/** Every value moves in one direction with the level: no spikes and no easy level 2. */
export function levelRules(level: number): LevelRules {
  const t = clamp((level - 1) / (MAX_LEVEL - 1), 0, 1);
  return {
    level,
    // The quadratic part keeps the first levels short and saves the big jumps for the end.
    budget: Math.round(16 + 3.2 * (level - 1) + 0.16 * (level - 1) ** 2),
    wave: 3.5 + level * 0.7,
    waveGap: lerp(11, 6.5, t),
    maxAlive: Math.round(lerp(6, 24, t)),
    enemyHealth: 1 + 0.06 * (level - 1),
    enemyDamage: lerp(0.55, 1.45, t),
    enemySpeed: lerp(0.8, 1.1, t),
    bulletSpeed: lerp(0.8, 1.3, t),
    eliteChance: level < 6 ? 0 : lerp(0, 0.2, t),
  };
}

/** The same run seed and level always give the same map. */
export function levelWorld(runSeed: number, level: number): WorldSpec {
  const t = clamp((level - 1) / (MAX_LEVEL - 1), 0, 1);
  // Each block of six levels shows every kind once, in a seeded order.
  const block = Math.floor((level - 1) / WORLD_KINDS.length);
  const kinds = new Rng(mixSeed(runSeed, 900 + block)).shuffle([...WORLD_KINDS]);
  return {
    kind: kinds[(level - 1) % WORLD_KINDS.length]!,
    seed: mixSeed(runSeed, level),
    size: Math.round(lerp(1920, 3040, t) / 16) * 16,
    openness: lerp(0.74, 0.6, t),
    feature: lerp(250, 200, t),
  };
}
