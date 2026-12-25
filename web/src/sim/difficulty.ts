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
  bulletSpeed: number;
  eliteChance: number;
}

/** Every value moves in one direction with the level: no spikes and no easy level 2. */
export function levelRules(level: number): LevelRules {
  const t = clamp((level - 1) / (MAX_LEVEL - 1), 0, 1);
  return {
    level,
    budget: Math.round(20 + 5.5 * (level - 1)),
    wave: 6 + level * 0.9,
    waveGap: lerp(9, 6, t),
    maxAlive: Math.round(lerp(12, 28, t)),
    enemyHealth: 1 + 0.09 * (level - 1),
    enemyDamage: 1 + 0.035 * (level - 1),
    bulletSpeed: lerp(1, 1.4, t),
    eliteChance: level < 3 ? 0 : lerp(0.05, 0.22, t),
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
