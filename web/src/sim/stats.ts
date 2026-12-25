/** Everything an upgrade can change. Offers edit a copy of this object. */
export interface Stats {
  maxHealth: number;
  maxShield: number;
  /** Shield points per second, after `REGEN_DELAY` seconds without damage. */
  shieldRegen: number;
  /** Units per second. */
  speed: number;
  /** Units per second squared. */
  accel: number;
  /** Radians per second. */
  turn: number;
  damage: number;
  /** Seconds between shots. */
  fireInterval: number;
  shots: number;
  pierce: number;
  bulletSpeed: number;
  magnet: number;
  sideGuns: boolean;
  rearGun: boolean;
  pinwheel: boolean;
  /** Multiplies the size of enemy waves. */
  threat: number;
  /** Multiplies collected data. */
  dataGain: number;
}

export const REGEN_DELAY = 3;

/**
 * Starting ship. Speed, shield and regeneration are the original values; per-frame ones were
 * converted at 60 fps (turn 0.05/frame, acceleration 5/frame).
 */
export const BASE_STATS: Readonly<Stats> = {
  maxHealth: 100,
  maxShield: 100,
  shieldRegen: 6,
  speed: 300,
  accel: 300,
  turn: 3,
  damage: 10,
  fireInterval: 0.2,
  shots: 1,
  pierce: 0,
  bulletSpeed: 640,
  magnet: 110,
  sideGuns: false,
  rearGun: false,
  pinwheel: false,
  threat: 1,
  dataGain: 1,
};
