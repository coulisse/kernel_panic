import { angleDelta, type Vec } from '../src/core/math';
import type { Input } from '../src/sim/game';
import { Game } from '../src/sim/game';
import { FlowField } from '../src/sim/nav';
import { lineOfSight } from '../src/sim/world/field';
import { generateWorld } from '../src/sim/world/generate';

/** A plain player: it hunts the closest target, sidesteps nothing and leaves when it can. */
export class Bot {
  private readonly flow = new FlowField();
  private ticks = 0;

  constructor(private readonly overtime = 0) {}

  play(game: Game): Input {
    const { world, player } = game;
    if (!world) return { turn: 0, heading: null, thrust: false, brake: false, fire: false };
    const leaving = game.gate !== null && game.director.overtime >= this.overtime;
    const targets: Vec[] = [...game.enemies];
    targets.sort((a, b) => dist(a, player) - dist(b, player));
    const enemy = targets[0];
    const goal = leaving && game.gate ? game.gate : (enemy ?? world.gate);
    if (this.ticks++ % 15 === 0) this.flow.update(world, goal);

    const direct = lineOfSight(world, player, goal, 16);
    const way = direct ? null : this.flow.direction(world, player.x, player.y);
    const travel = way
      ? Math.atan2(way.y, way.x)
      : Math.atan2(goal.y - player.y, goal.x - player.x);
    const seen = enemy && lineOfSight(world, player, enemy, 4) && dist(enemy, player) < 520;
    const aim = seen && enemy ? Math.atan2(enemy.y - player.y, enemy.x - player.x) : travel;
    const heading = leaving ? travel : aim;
    const far = dist(goal, player) > 260 || leaving;
    return {
      turn: 0,
      heading,
      thrust: far && Math.abs(angleDelta(player.angle, heading)) < 0.8,
      brake: !far,
      fire: seen === true,
    };
  }
}

const dist = (a: Vec, b: Vec): number => Math.hypot(a.x - b.x, a.y - b.y);

export interface LevelLog {
  level: number;
  seconds: number;
  data: number;
  health: number;
  kills: number;
}

/** Plays a whole run and logs every completed level. */
export function playRun(
  seed: number,
  options: { immortal?: boolean; maxLevel?: number; overtime?: number } = {},
): { game: Game; log: LevelLog[] } {
  const game = new Game(seed);
  const bot = new Bot(options.overtime);
  const log: LevelLog[] = [];
  const maxLevel = options.maxLevel ?? 99;
  let earned = 0;
  let start = 0;
  for (let i = 0; i < 60 * 60 * 40; i++) {
    if (game.phase === 'waiting') {
      if (game.level > maxLevel) break;
      game.enter(generateWorld(game.worldSpec()));
      earned = game.data;
      start = game.time;
    }
    if (game.phase === 'dead' || game.phase === 'won') break;
    if (game.phase === 'shop') {
      log.push({
        level: game.level,
        seconds: Math.round(game.time - start),
        data: Math.round(game.data - earned),
        health: Math.round(game.player.health),
        kills: game.kills,
      });
      if (!game.buy(1) && !game.buy(0) && !game.buy(2)) game.skipShop();
      continue;
    }
    if (options.immortal) game.player.health = game.stats.maxHealth;
    game.step(bot.play(game));
    if (options.immortal && game.time - start > 240) break;
  }
  return { game, log };
}
