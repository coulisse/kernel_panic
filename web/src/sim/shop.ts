import type { Rng } from '../core/rng';
import type { Stats } from './stats';

/** stable: pay data. overclock: pay less, lose something. corrupted: free, but it bites. */
export type Tier = 'stable' | 'overclock' | 'corrupted';

interface OfferDef {
  id: string;
  name: string;
  tier: Tier;
  gain: string;
  loss?: string;
  cost: number;
  apply: (s: Stats) => void;
  /** Health restored on purchase. */
  repair?: number;
  when?: (s: Stats) => boolean;
}

export interface Offer {
  id: string;
  name: string;
  tier: Tier;
  gain: string;
  loss: string | null;
  price: number;
}

export const OFFERS: readonly OfferDef[] = [
  {
    id: 'shield',
    name: 'Shield Cache',
    tier: 'stable',
    gain: '+25 shield',
    cost: 34,
    apply: (s) => (s.maxShield += 25),
    when: (s) => s.maxShield < 250,
  },
  {
    id: 'regen',
    name: 'Auto Restart',
    tier: 'stable',
    gain: '+50% shield regen',
    cost: 30,
    apply: (s) => (s.shieldRegen *= 1.5),
    when: (s) => s.shieldRegen > 0 && s.shieldRegen < 30,
  },
  {
    id: 'patch',
    name: 'Hot Patch',
    tier: 'stable',
    gain: '+15 hull, repair 60',
    cost: 30,
    repair: 60,
    apply: (s) => (s.maxHealth += 15),
    when: (s) => s.maxHealth < 220,
  },
  {
    id: 'thrusters',
    name: 'Bus Upgrade',
    tier: 'stable',
    gain: '+10% speed, +20% thrust',
    cost: 28,
    apply: (s) => {
      s.speed *= 1.1;
      s.accel *= 1.2;
    },
    when: (s) => s.speed < 470,
  },
  {
    id: 'gyro',
    name: 'Fast Pointer',
    tier: 'stable',
    gain: '+15% turn rate',
    cost: 24,
    apply: (s) => (s.turn *= 1.15),
    when: (s) => s.turn < 5.5,
  },
  {
    id: 'damage',
    name: 'Wider Registers',
    tier: 'stable',
    gain: '+20% damage',
    cost: 38,
    apply: (s) => (s.damage *= 1.2),
  },
  {
    id: 'magnet',
    name: 'Garbage Collector',
    tier: 'stable',
    gain: '+60% pickup range, +10% data',
    cost: 24,
    apply: (s) => {
      s.magnet *= 1.6;
      s.dataGain *= 1.1;
    },
    when: (s) => s.magnet < 420,
  },
  {
    id: 'overclock',
    name: 'Overclock',
    tier: 'overclock',
    gain: '+30% fire rate',
    loss: '-20 shield',
    cost: 22,
    apply: (s) => {
      s.fireInterval /= 1.3;
      s.maxShield -= 20;
    },
    when: (s) => s.maxShield >= 60 && s.fireInterval > 0.075,
  },
  {
    id: 'unsafe',
    name: 'Unsafe Block',
    tier: 'overclock',
    gain: '+45% damage',
    loss: '-15 hull',
    cost: 24,
    apply: (s) => {
      s.damage *= 1.45;
      s.maxHealth -= 15;
    },
    when: (s) => s.maxHealth >= 60,
  },
  {
    id: 'twin',
    name: 'Second Thread',
    tier: 'overclock',
    gain: '+1 shot',
    loss: '-20% damage per shot',
    cost: 26,
    apply: (s) => {
      s.shots += 1;
      s.damage *= 0.8;
    },
    when: (s) => s.shots < 6,
  },
  {
    id: 'pierce',
    name: 'Buffer Overrun',
    tier: 'overclock',
    gain: 'shots pierce +1 enemy',
    loss: '-12% fire rate',
    cost: 22,
    apply: (s) => {
      s.pierce += 1;
      s.fireInterval /= 0.88;
    },
    when: (s) => s.pierce < 3,
  },
  {
    id: 'afterburner',
    name: 'Turbo Button',
    tier: 'overclock',
    gain: '+22% speed',
    loss: '-10% turn rate',
    cost: 18,
    apply: (s) => {
      s.speed *= 1.22;
      s.turn *= 0.9;
    },
    when: (s) => s.speed < 470 && s.turn > 2.2,
  },
  {
    id: 'side',
    name: 'Side Channels',
    tier: 'overclock',
    gain: 'left and right guns',
    loss: '-10% speed',
    cost: 30,
    apply: (s) => {
      s.sideGuns = true;
      s.speed *= 0.9;
    },
    when: (s) => !s.sideGuns,
  },
  {
    id: 'rear',
    name: 'Back Door',
    tier: 'overclock',
    gain: 'rear gun',
    loss: '-15% shield regen',
    cost: 20,
    apply: (s) => {
      s.rearGun = true;
      s.shieldRegen *= 0.85;
    },
    when: (s) => !s.rearGun,
  },
  {
    id: 'forkbomb',
    name: 'Fork Bomb',
    tier: 'corrupted',
    gain: '+2 shots',
    loss: '+20% enemies',
    cost: 0,
    apply: (s) => {
      s.shots += 2;
      s.threat *= 1.2;
    },
    when: (s) => s.shots < 5,
  },
  {
    id: 'root',
    name: 'Root Access',
    tier: 'corrupted',
    gain: '+70% damage',
    loss: 'shield regen halved',
    cost: 0,
    apply: (s) => {
      s.damage *= 1.7;
      s.shieldRegen *= 0.5;
    },
    when: (s) => s.shieldRegen > 2,
  },
  {
    id: 'overflow',
    name: 'Integer Overflow',
    tier: 'corrupted',
    gain: '+70% data',
    loss: '+15% enemies',
    cost: 0,
    apply: (s) => {
      s.dataGain *= 1.7;
      s.threat *= 1.15;
    },
    when: (s) => s.dataGain < 5,
  },
  {
    id: 'zombie',
    name: 'Zombie Process',
    tier: 'corrupted',
    gain: 'full repair, +20 hull',
    loss: '+15% enemies',
    cost: 0,
    repair: 9999,
    apply: (s) => {
      s.maxHealth += 20;
      s.threat *= 1.15;
    },
  },
  {
    id: 'pinwheel',
    name: 'Broadcast Storm',
    tier: 'corrupted',
    gain: '8-way burst every second',
    loss: '-40% shield',
    cost: 0,
    apply: (s) => {
      s.pinwheel = true;
      s.maxShield *= 0.6;
    },
    when: (s) => !s.pinwheel,
  },
];

const BY_ID = new Map(OFFERS.map((o) => [o.id, o]));

export function offerDef(id: string): OfferDef {
  const def = BY_ID.get(id);
  if (!def) throw new Error(`Unknown offer: ${id}`);
  return def;
}

export const priceAt = (cost: number, level: number): number =>
  Math.round(cost * (0.5 + 0.21 * (level - 1)));

export const rerollPrice = (level: number, rerolls: number): number =>
  priceAt(6, level) * (rerolls + 1);

/** One offer per tier, so every stop is a choice between safe, risky and dangerous. */
export function rollOffers(
  rng: Rng,
  stats: Stats,
  level: number,
  exclude: readonly string[] = [],
): Offer[] {
  return (['stable', 'overclock', 'corrupted'] as const).flatMap((tier) => {
    const valid = OFFERS.filter((o) => o.tier === tier && (o.when?.(stats) ?? true));
    const fresh = valid.filter((o) => !exclude.includes(o.id));
    const pool = fresh.length > 0 ? fresh : valid;
    if (pool.length === 0) return [];
    const def = rng.pick(pool);
    return [
      {
        id: def.id,
        name: def.name,
        tier,
        gain: def.gain,
        loss: def.loss ?? null,
        price: priceAt(def.cost, level),
      },
    ];
  });
}
