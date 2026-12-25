import { DT } from '../core/loop';
import type { Vec } from '../core/math';
import type { EnemyKind } from './entities';
import { ENEMIES } from './entities';
import type { Game } from './game';

const KINDS = (Object.keys(ENEMIES) as EnemyKind[]).filter((k) => ENEMIES[k].weight > 0);
/** Share of the level's threat to destroy before the gate opens. All of it is always spawned. */
const GATE_SHARE = 0.75;
const BONUS_EVERY = 10;
const BONUS_STEP = 0.25;
const MAX_BONUS = 3;
export const ENRAGE_AFTER = 30;

/** Paces a level: waves, gate, then overtime where staying pays more and hurts more. */
export class Director {
  wave = 0;
  destroyed = 0;
  /** Seconds since the gate opened. */
  overtime = 0;
  /** Multiplies data and score; it only grows after the gate has opened. */
  bonus = 1;
  enraged = false;
  private budget = 0;
  private spawned = 0;
  private timer = 0;
  private turrets = new Set<number>();

  start(game: Game): void {
    this.wave = 0;
    this.destroyed = 0;
    this.overtime = 0;
    this.bonus = 1;
    this.enraged = false;
    this.budget = game.rules.budget * game.stats.threat;
    this.spawned = 0;
    this.timer = 1.2;
    this.turrets.clear();
  }

  /** 0..1, how close the gate is to opening. */
  get charge(): number {
    return Math.min(1, this.destroyed / (this.budget * GATE_SHARE));
  }

  onKill(cost: number): void {
    this.destroyed += cost;
  }

  update(game: Game): void {
    this.timer -= DT;
    if (!game.gate && this.charge >= 1) this.openGate(game);
    if (game.gate) this.updateOvertime(game);

    const alive = game.enemies.reduce((sum, e) => sum + ENEMIES[e.kind].cost, 0);
    const wave = game.rules.wave * Math.sqrt(game.stats.threat);
    const quiet = game.incoming.length === 0 && alive < wave * 0.34;
    if (this.timer > 0 && !(quiet && this.timer < game.rules.waveGap - 1.4)) return;
    if (!game.gate && this.spawned >= this.budget) {
      // Nothing left to spawn: with every enemy gone the gate must already be open.
      if (alive === 0 && game.incoming.length === 0) this.destroyed = this.budget;
      return;
    }
    this.spawnWave(game, wave);
  }

  private openGate(game: Game): void {
    if (!game.world) return;
    game.gate = { ...game.world.gate };
    this.timer = 4;
    game.emit({ type: 'gate-open', x: game.gate.x, y: game.gate.y });
  }

  private updateOvertime(game: Game): void {
    this.overtime += DT;
    const bonus = Math.min(MAX_BONUS, 1 + Math.floor(this.overtime / BONUS_EVERY) * BONUS_STEP);
    if (bonus > this.bonus) {
      this.bonus = bonus;
      game.emit({ type: 'bonus', bonus });
    }
    if (!this.enraged && this.overtime >= ENRAGE_AFTER) {
      this.enraged = true;
      game.emit({ type: 'enrage' });
    }
  }

  private spawnWave(game: Game, size: number): void {
    const { rules, rng } = game;
    this.wave++;
    this.timer = rules.waveGap;
    const overtime = game.gate !== null;
    // Overtime waves grow for as long as the player keeps refusing to leave.
    let points = overtime ? size * (0.7 + this.overtime / 40) : size;
    if (!overtime) points = Math.min(points, this.budget - this.spawned);
    const pool = KINDS.filter((k) => ENEMIES[k].from <= rules.level);
    let room = rules.maxAlive - game.enemies.length - game.incoming.length;
    const eliteChance = rules.eliteChance + (overtime ? 0.12 : 0);
    let announced = false;
    while (points > 0 && room > 0) {
      const options = pool.filter((k) => ENEMIES[k].cost <= Math.max(1, points));
      const kind = weighted(game, options);
      const elite = rng.chance(eliteChance) && kind !== 'turret';
      const placed = this.placeEnemy(game, kind, elite);
      if (!placed) break;
      announced = true;
      points -= ENEMIES[placed].cost;
      if (!overtime) this.spawned += ENEMIES[placed].cost;
      room--;
    }
    if (announced) game.emit({ type: 'wave', wave: this.wave });
  }

  /** Returns what was really placed: a turret without a free wall becomes a drone. */
  private placeEnemy(game: Game, kind: EnemyKind, elite: boolean): EnemyKind | null {
    const { world, player, rng } = game;
    if (!world) return null;
    if (kind === 'turret') {
      const free = world.anchors
        .map((a, i) => ({ a, i, d: Math.hypot(a.x - player.x, a.y - player.y) }))
        .filter(({ i, d }) => !this.turrets.has(i) && d > 320);
      if (free.length > 0) {
        free.sort((p, q) => p.d - q.d);
        const { a, i } = free[rng.int(0, Math.min(2, free.length - 1))]!;
        this.turrets.add(i);
        const at = { x: a.x + a.nx * 12, y: a.y + a.ny * 12 };
        game.announce('turret', false, at, Math.atan2(a.ny, a.nx));
        return kind;
      }
      kind = 'drone';
    }
    const spot = this.spawnPoint(game, world.enemySpawns);
    if (!spot) return null;
    game.announce(kind, elite, spot, rng.range(0, Math.PI * 2));
    return kind;
  }

  /** Close enough to matter soon, far enough to be seen coming. */
  private spawnPoint(game: Game, spots: readonly Vec[]): Vec | null {
    const { player, rng } = game;
    const free = spots
      .map((p) => ({ p, d: Math.hypot(p.x - player.x, p.y - player.y) }))
      .filter(({ p, d }) => d > 300 && game.incoming.every((i) => i.x !== p.x || i.y !== p.y));
    if (free.length === 0) return null;
    free.sort((a, b) => a.d - b.d);
    return free[rng.int(0, Math.min(9, free.length - 1))]!.p;
  }
}

function weighted(game: Game, kinds: EnemyKind[]): EnemyKind {
  const total = kinds.reduce((sum, k) => sum + ENEMIES[k].weight, 0);
  let pick = game.rng.range(0, total);
  for (const kind of kinds) {
    pick -= ENEMIES[kind].weight;
    if (pick <= 0) return kind;
  }
  return 'drone';
}
