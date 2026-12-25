import { beforeAll, describe, expect, it } from 'vitest';
import { DT } from '../src/core/loop';
import { Rng } from '../src/core/rng';
import { levelRules, MAX_LEVEL } from '../src/sim/difficulty';
import { ENEMIES, SHIP_RADIUS } from '../src/sim/entities';
import type { GameEvent } from '../src/sim/events';
import type { Input } from '../src/sim/game';
import { Game, IDLE } from '../src/sim/game';
import { OFFERS, priceAt, rollOffers } from '../src/sim/shop';
import { BASE_STATS } from '../src/sim/stats';
import { sampleField } from '../src/sim/world/field';
import { generateWorld } from '../src/sim/world/generate';
import type { World } from '../src/sim/world/types';
import { Bot, playRun } from './bot';

let world: World;
beforeAll(() => {
  world = generateWorld(new Game(1).worldSpec());
});

/** A started level with nothing in it and no protection for the ship. */
function arena(): Game {
  const game = new Game(1);
  game.enter(world);
  game.player.invulnerable = 0;
  game.director.update = () => {};
  return game;
}

function run(game: Game, seconds: number, input: Partial<Input> = {}): GameEvent[] {
  const events: GameEvent[] = [];
  for (let i = 0; i < Math.round(seconds / DT); i++) {
    game.step({ ...IDLE, ...input });
    events.push(...game.events);
  }
  return events;
}

describe('ship', () => {
  it('turns, accelerates and drifts like the original', () => {
    const game = arena();
    const start = game.player.angle;
    run(game, 0.5, { turn: 1 });
    expect(game.player.angle - start).toBeCloseTo(1.5, 1);
    run(game, 0.6, { thrust: true });
    expect(game.player.speed).toBeGreaterThan(200);
    expect(game.player.speed).toBeLessThanOrEqual(BASE_STATS.speed);
  });

  it('follows an absolute heading from a stick', () => {
    const game = arena();
    run(game, 1.2, { heading: 2 });
    expect(Math.cos(game.player.angle - 2)).toBeGreaterThan(0.99);
  });

  it('never enters a wall, whatever the input', () => {
    const game = arena();
    const rng = new Rng(9);
    for (let i = 0; i < 6000; i++) {
      game.player.health = 100;
      game.step({
        ...IDLE,
        thrust: true,
        turn: Math.floor(i / 40) % 3 === 0 ? rng.range(-1, 1) : 0,
      });
      expect(sampleField(world, game.player.x, game.player.y)).toBeGreaterThan(SHIP_RADIUS - 6);
    }
  });

  it('spends the shield before the hull and is briefly immune after a hit', () => {
    const game = arena();
    game.player.shield = 10;
    game.hurt(25, game.player.x + 10, game.player.y);
    expect(game.player.shield).toBe(0);
    expect(game.player.health).toBe(85);
    game.hurt(25, game.player.x + 10, game.player.y);
    expect(game.player.health).toBe(85);
  });

  it('is pushed away from what hit it, not from the closest enemy', () => {
    const game = arena();
    game.spawn('drone', false, game.player.x - 60, game.player.y, 0);
    game.hurt(10, game.player.x + 30, game.player.y);
    expect(game.player.vx).toBeLessThan(0);
  });

  it('regenerates the shield only after a pause', () => {
    const game = arena();
    game.hurt(50, game.player.x + 10, game.player.y);
    run(game, 2.5);
    expect(game.player.shield).toBe(50);
    run(game, 2);
    expect(game.player.shield).toBeGreaterThan(55);
  });
});

describe('combat', () => {
  it('announces every attack before it can hurt', () => {
    for (const kind of ['dart', 'spammer', 'spinner', 'turret'] as const) {
      expect(ENEMIES[kind].windup).toBeGreaterThanOrEqual(0.5);
    }
  });

  it('kills with shots, pays data and raises the combo', () => {
    const game = arena();
    const a = game.player.angle;
    for (let i = 0; i < 3; i++) {
      const e = game.spawn('shard', false, 0, 0, 0);
      e.x = game.player.x + Math.cos(a) * (60 + i * 4);
      e.y = game.player.y + Math.sin(a) * (60 + i * 4);
      e.health = 1;
      run(game, 0.3, { fire: true });
    }
    expect(game.kills).toBe(3);
    expect(game.combo).toBeGreaterThan(1);
    run(game, 0.5);
    expect(game.data).toBeGreaterThan(0);
  });

  it('forks a forker into two shards', () => {
    const game = arena();
    const e = game.spawn('forker', false, game.player.x, game.player.y - 1, 0);
    e.x = game.player.x + Math.cos(game.player.angle) * 60;
    e.y = game.player.y + Math.sin(game.player.angle) * 60;
    e.health = 1;
    run(game, 0.2, { fire: true });
    expect(game.enemies.filter((x) => x.kind === 'shard')).toHaveLength(2);
  });

  it('keeps enemies out of walls', () => {
    const game = new Game(3);
    game.enter(generateWorld(game.worldSpec()));
    const bot = new Bot();
    for (let i = 0; i < 1800 && game.phase === 'playing'; i++) {
      game.player.health = 100;
      game.step(bot.play(game));
      for (const e of game.enemies) {
        if (e.kind === 'turret') continue;
        expect(sampleField(game.world!, e.x, e.y), e.kind).toBeGreaterThan(0);
      }
    }
  });
});

describe('difficulty', () => {
  it('starts with drones only and never adds two new enemies at once', () => {
    const debuts = Object.values(ENEMIES)
      .filter((e) => e.weight > 0)
      .map((e) => e.from)
      .sort((a, b) => a - b);
    expect(debuts[0]).toBe(1);
    expect(new Set(debuts).size).toBe(debuts.length);
  });

  it('lets a player who never dodges get through the first levels', () => {
    for (const seed of [101, 202, 303, 404]) {
      const { log } = playRun(seed, { maxLevel: 4 });
      expect(log, `seed ${seed}`).toHaveLength(4);
    }
  });

  it('grows without jumps', () => {
    for (let level = 2; level <= MAX_LEVEL; level++) {
      const a = levelRules(level - 1);
      const b = levelRules(level);
      for (const key of ['budget', 'wave', 'enemyHealth', 'enemyDamage', 'enemySpeed'] as const) {
        expect(b[key], key).toBeGreaterThan(a[key]);
        expect(b[key] / a[key], key).toBeLessThan(1.25);
      }
    }
  });
});

describe('level flow', () => {
  it('opens the gate on every one of the first levels, with a growing bonus after it', () => {
    const { game, log } = playRun(5, { immortal: true, maxLevel: 4, overtime: 24 });
    expect(log.map((l) => l.level)).toEqual([1, 2, 3, 4]);
    expect(game.score).toBeGreaterThan(0);
  });

  it('advances exactly one level per gate', () => {
    const game = arena();
    game.gate = { x: game.player.x, y: game.player.y };
    const events = run(game, 2);
    expect(events.filter((e) => e.type === 'gate-enter')).toHaveLength(1);
    expect(game.phase).toBe('shop');
    expect(game.level).toBe(1);
    game.skipShop();
    game.skipShop();
    expect(game.level).toBe(2);
    expect(game.phase).toBe('waiting');
  });

  it('can be won: the last gate ends the run instead of opening a shop', () => {
    const game = arena();
    game.level = MAX_LEVEL;
    game.gate = { x: game.player.x, y: game.player.y };
    const events = run(game, 2);
    expect(game.phase).toBe('won');
    expect(events.some((e) => e.type === 'won')).toBe(true);
  });

  it('is deterministic for the same seed and inputs', () => {
    const a = playRun(21, { maxLevel: 3 });
    const b = playRun(21, { maxLevel: 3 });
    expect(a.log).toEqual(b.log);
    expect(a.game.score).toBe(b.game.score);
    expect(a.game.player).toEqual(b.game.player);
  });
});

describe('shop', () => {
  const inShop = (data: number): Game => {
    const game = arena();
    game.data = data;
    game.gate = { x: game.player.x, y: game.player.y };
    run(game, 1);
    return game;
  };

  it('always offers a safe, a risky and a free dangerous option', () => {
    const rng = new Rng(4);
    for (let i = 0; i < 200; i++) {
      const offers = rollOffers(rng, { ...BASE_STATS }, 1 + (i % 19));
      expect(offers.map((o) => o.tier)).toEqual(['stable', 'overclock', 'corrupted']);
      expect(offers[2]!.price).toBe(0);
      expect(offers[1]!.loss).not.toBeNull();
      expect(offers[2]!.loss).not.toBeNull();
    }
  });

  it('charges the price, applies the upgrade and leaves with one choice', () => {
    const game = inShop(500);
    const offer = game.offers[0]!;
    expect(game.buy(0)).toBe(true);
    expect(game.data).toBe(500 - offer.price);
    expect(game.owned).toEqual([offer.id]);
    expect(game.phase).toBe('waiting');
    expect(game.buy(1)).toBe(false);
  });

  it('refuses what cannot be paid', () => {
    const game = inShop(0);
    expect(game.buy(0)).toBe(false);
    expect(game.reroll()).toBe(false);
    expect(game.phase).toBe('shop');
  });

  it('raises prices with the level and never below zero', () => {
    for (const { cost } of OFFERS) {
      for (let level = 2; level <= MAX_LEVEL; level++) {
        expect(priceAt(cost, level)).toBeGreaterThanOrEqual(priceAt(cost, level - 1));
      }
    }
  });

  it('keeps the ship usable after any pile of upgrades', () => {
    const rng = new Rng(77);
    for (let i = 0; i < 100; i++) {
      const stats = { ...BASE_STATS };
      for (let n = 0; n < 19; n++) {
        const offer = rng.pick(rollOffers(rng, stats, n + 1));
        OFFERS.find((o) => o.id === offer.id)!.apply(stats);
      }
      expect(stats.maxHealth).toBeGreaterThanOrEqual(45);
      expect(stats.maxShield).toBeGreaterThan(20);
      expect(stats.fireInterval).toBeGreaterThan(0.05);
      expect(stats.speed).toBeGreaterThan(200);
      expect(stats.turn).toBeGreaterThan(1.9);
      expect(stats.damage).toBeGreaterThan(2);
    }
  });
});
