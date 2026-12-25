import { DT } from '../core/loop';
import type { Vec } from '../core/math';
import { angleDelta, approach, clamp, sweep, TAU } from '../core/math';
import { mixSeed, Rng } from '../core/rng';
import type { LevelRules } from './difficulty';
import { levelRules, levelWorld, MAX_LEVEL } from './difficulty';
import { Director } from './director';
import type { Bullet, Enemy, Incoming, Pickup, Player } from './entities';
import { SHIP_HITBOX, SHIP_RADIUS } from './entities';
import type { GameEvent } from './events';
import { updateEnemy } from './enemies';
import { ENEMIES, INCOMING_TIME } from './entities';
import type { EnemyKind } from './entities';
import { FlowField } from './nav';
import type { Offer } from './shop';
import { offerDef, rerollPrice, rollOffers } from './shop';
import type { Stats } from './stats';
import { BASE_STATS, REGEN_DELAY } from './stats';
import { fieldNormal, sampleField } from './world/field';
import type { World, WorldSpec } from './world/types';

export interface Input {
  /** -1 left, 1 right. */
  turn: number;
  /** Absolute direction asked by a stick, in radians; null when unused. */
  heading: number | null;
  thrust: boolean;
  brake: boolean;
  fire: boolean;
}

export const IDLE: Input = { turn: 0, heading: null, thrust: false, brake: false, fire: false };

export type Phase = 'waiting' | 'playing' | 'warping' | 'shop' | 'dead' | 'won';

const MIN_SPEED = 50;
const BRAKE = 840;
const COAST = 240;
/** The original blended 8% of the velocity per frame; this is the same rate per second. */
const GRIP = -Math.log(1 - 0.08) * 60;
const COMBO_TIME = 3;
export const MAX_COMBO = 8;
const WARP_TIME = 0.6;
const HIT_IMMUNITY = 0.55;
const START_IMMUNITY = 2;
const WALL_DAMAGE = 8;
/** Hull restored by every jump. */
const JUMP_REPAIR = 12;
export const GATE_RADIUS = 46;

/**
 * The whole game without any input device, screen or sound. Given the same seed, worlds and
 * inputs it always produces the same run.
 */
export class Game {
  phase: Phase = 'waiting';
  level = 1;
  rules: LevelRules = levelRules(1);
  world: World | null = null;
  stats: Stats = { ...BASE_STATS };
  data = 0;
  score = 0;
  kills = 0;
  combo = 1;
  comboTimer = 0;
  comboKills = 0;
  time = 0;
  offers: Offer[] = [];
  rerolls = 0;
  readonly owned: string[] = [];

  player: Player = newPlayer();
  enemies: Enemy[] = [];
  bullets: Bullet[] = [];
  pickups: Pickup[] = [];
  incoming: Incoming[] = [];
  gate: Vec | null = null;
  readonly director = new Director();
  readonly flow = new FlowField();
  events: GameEvent[] = [];

  /** Ticks during which only the picture lives: the pause that gives weight to big hits. */
  freeze = 0;
  hitstop = true;
  rng: Rng;
  private ids = 1;
  private warp = 0;
  private tick = 0;

  constructor(readonly seed: number) {
    this.rng = new Rng(mixSeed(seed, 0x5eed));
  }

  /** The map the current level needs; the caller generates it and passes it to `enter`. */
  worldSpec(level = this.level): WorldSpec {
    return levelWorld(this.seed, level);
  }

  enter(world: World): void {
    if (this.phase !== 'waiting') throw new Error(`Cannot enter a level while ${this.phase}`);
    this.world = world;
    this.rules = levelRules(this.level);
    this.enemies = [];
    this.bullets = [];
    this.pickups = [];
    this.incoming = [];
    this.gate = null;
    const health = this.player.health;
    this.player = newPlayer();
    this.player.health = Math.min(
      health + (this.level > 1 ? JUMP_REPAIR : 0),
      this.stats.maxHealth,
    );
    this.player.shield = this.stats.maxShield;
    this.player.invulnerable = START_IMMUNITY;
    this.player.x = this.player.px = world.spawn.x;
    this.player.y = this.player.py = world.spawn.y;
    const away = fieldNormal(world, world.spawn.x, world.spawn.y);
    this.player.angle = Math.atan2(away.y, away.x);
    this.comboTimer = COMBO_TIME;
    this.combo = 1;
    this.comboKills = 0;
    this.director.start(this);
    this.phase = 'playing';
    this.emit({ type: 'level-start', level: this.level });
  }

  /** Advances one tick. Read `events` afterwards; the next call clears them. */
  step(input: Input): void {
    this.events = [];
    if (this.phase === 'warping') {
      this.stepWarp();
      return;
    }
    if (this.phase !== 'playing' || !this.world) return;
    if (this.freeze > 0) {
      this.freeze--;
      return;
    }
    this.tick++;
    this.time += DT;
    this.stepPlayer(input, this.world);
    if (this.tick % 12 === 1) this.flow.update(this.world, this.player);
    this.stepIncoming();
    for (const enemy of this.enemies) {
      updateEnemy(this, enemy, this.world);
      if (this.over()) return;
    }
    this.separateEnemies();
    this.stepBullets(this.world);
    if (this.over()) return;
    this.stepPickups();
    this.comboTimer -= DT;
    if (this.comboTimer <= 0 && this.combo > 1) this.breakCombo(this.combo - 1);
    this.director.update(this);
    this.checkGate();
  }

  emit(event: GameEvent): void {
    this.events.push(event);
  }

  // --- Shop -------------------------------------------------------------------------------------

  /** Buys an offer and leaves at once: one tap is the whole visit. */
  buy(index: number): boolean {
    const offer = this.offers[index];
    if (this.phase !== 'shop' || !offer || offer.price > this.data) return false;
    const def = offerDef(offer.id);
    this.data -= offer.price;
    const before = this.stats.maxHealth;
    def.apply(this.stats);
    // Extra hull arrives already filled; lost hull never kills.
    const bonus = Math.max(0, this.stats.maxHealth - before) + (def.repair ?? 0);
    this.player.health = clamp(this.player.health + bonus, 1, this.stats.maxHealth);
    this.owned.push(offer.id);
    this.emit({ type: 'buy', id: offer.id });
    this.leaveShop();
    return true;
  }

  reroll(): boolean {
    const price = rerollPrice(this.level, this.rerolls);
    if (this.phase !== 'shop' || this.data < price) return false;
    this.data -= price;
    this.rerolls++;
    const seen = this.offers.map((o) => o.id);
    this.offers = rollOffers(this.rng, this.stats, this.level, seen);
    return true;
  }

  skipShop(): void {
    if (this.phase === 'shop') this.leaveShop();
  }

  private leaveShop(): void {
    this.offers = [];
    this.level++;
    this.phase = 'waiting';
  }

  // --- Player -----------------------------------------------------------------------------------

  private stepPlayer(input: Input, world: World): void {
    const p = this.player;
    const s = this.stats;
    p.px = p.x;
    p.py = p.y;
    p.sinceHit += DT;
    p.invulnerable = Math.max(0, p.invulnerable - DT);
    p.graceBounce = Math.max(0, p.graceBounce - DT);
    if (p.sinceHit >= REGEN_DELAY) p.shield = approach(p.shield, s.maxShield, s.shieldRegen * DT);

    if (input.heading !== null) {
      const delta = angleDelta(p.angle, input.heading);
      // A stick states where to go, so the ship may turn faster than with the arrow keys.
      p.angle += clamp(delta, -s.turn * 1.8 * DT, s.turn * 1.8 * DT);
    } else {
      p.angle += clamp(input.turn, -1, 1) * s.turn * DT;
    }
    if (input.thrust) p.speed += s.accel * DT;
    else if (input.brake) p.speed -= BRAKE * DT;
    else p.speed = approach(p.speed, MIN_SPEED, COAST * DT);
    p.speed = clamp(p.speed, MIN_SPEED, s.speed);
    p.thrust = approach(p.thrust, input.thrust ? 1 : 0, DT * 5);

    const grip = 1 - Math.exp(-GRIP * DT);
    p.vx += (Math.cos(p.angle) * p.speed - p.vx) * grip;
    p.vy += (Math.sin(p.angle) * p.speed - p.vy) * grip;
    p.x += p.vx * DT;
    p.y += p.vy * DT;
    this.collidePlayer(world);
    this.shoot(input.fire);
  }

  private collidePlayer(world: World): void {
    const p = this.player;
    for (let i = 0; i < 3; i++) {
      const d = sampleField(world, p.x, p.y);
      if (d >= SHIP_RADIUS) return;
      const n = fieldNormal(world, p.x, p.y);
      if (n.x === 0 && n.y === 0) {
        p.x = p.px;
        p.y = p.py;
        return;
      }
      p.x += n.x * (SHIP_RADIUS - d);
      p.y += n.y * (SHIP_RADIUS - d);
      const into = -(p.vx * n.x + p.vy * n.y);
      if (into <= 0) continue;
      const force = clamp(into / 300, 0, 1.5);
      const push = into * 1.6 + 60 + 110 * force;
      p.vx += n.x * push;
      p.vy += n.y * push;
      p.speed = clamp(p.speed * (1 - 0.5 * force), MIN_SPEED, this.stats.speed);
      if (p.graceBounce > 0) continue;
      p.graceBounce = 0.15;
      this.emit({
        type: 'bounce',
        x: p.x - n.x * SHIP_RADIUS,
        y: p.y - n.y * SHIP_RADIUS,
        nx: n.x,
        ny: n.y,
        force,
      });
      // Brushing a wall is free; only a real crash costs shield.
      if (into > 150) this.hurt(WALL_DAMAGE * force, p.x - n.x * 20, p.y - n.y * 20, false);
    }
  }

  private shoot(fire: boolean): void {
    const p = this.player;
    const s = this.stats;
    p.reload -= DT;
    p.burstReload -= DT;
    if (!fire) return;
    if (p.reload <= 0) {
      p.reload = s.fireInterval;
      const gap = 0.075;
      for (let i = 0; i < s.shots; i++) {
        this.playerShot(p.angle + (i - (s.shots - 1) / 2) * gap, (i - (s.shots - 1) / 2) * 6, 1);
      }
      if (s.sideGuns) {
        this.playerShot(p.angle - Math.PI / 2, 0, 0.6);
        this.playerShot(p.angle + Math.PI / 2, 0, 0.6);
      }
      if (s.rearGun) this.playerShot(p.angle + Math.PI, 0, 0.7);
      this.emit({
        type: 'shot',
        x: p.x + Math.cos(p.angle) * 24,
        y: p.y + Math.sin(p.angle) * 24,
        angle: p.angle,
      });
    }
    if (s.pinwheel && p.burstReload <= 0) {
      p.burstReload = 1;
      for (let i = 0; i < 8; i++) this.playerShot(p.angle + ((i + 0.5) / 8) * TAU, 0, 0.8);
    }
  }

  private playerShot(angle: number, side: number, power: number): void {
    const p = this.player;
    const cos = Math.cos(angle);
    const sin = Math.sin(angle);
    this.addBullet({
      x: p.x + cos * 22 - sin * side,
      y: p.y + sin * 22 + cos * side,
      angle,
      speed: this.stats.bulletSpeed,
      damage: this.stats.damage * power,
      radius: 6,
      hostile: false,
      pierce: this.stats.pierce,
    });
  }

  addBullet(b: {
    x: number;
    y: number;
    angle: number;
    speed: number;
    damage: number;
    radius: number;
    hostile: boolean;
    pierce?: number;
  }): void {
    this.bullets.push({
      x: b.x,
      y: b.y,
      px: b.x,
      py: b.y,
      vx: Math.cos(b.angle) * b.speed,
      vy: Math.sin(b.angle) * b.speed,
      hostile: b.hostile,
      damage: b.damage,
      radius: b.radius,
      life: b.hostile ? 5 : 1.15,
      pierce: b.pierce ?? 0,
      hit: [],
      grazed: false,
    });
  }

  /** Damages the ship from a point, which also decides the direction of the knockback. */
  hurt(amount: number, fromX: number, fromY: number, knockback = true): void {
    const p = this.player;
    if (p.invulnerable > 0 || this.phase !== 'playing') return;
    const angle = Math.atan2(p.y - fromY, p.x - fromX);
    if (knockback) {
      p.vx = Math.cos(angle) * 300;
      p.vy = Math.sin(angle) * 300;
    }
    p.sinceHit = 0;
    p.invulnerable = HIT_IMMUNITY;
    const absorbed = Math.min(p.shield, amount);
    const hull = amount - absorbed;
    if (absorbed > 0 && p.shield - absorbed <= 0) this.emit({ type: 'shield-down' });
    p.shield -= absorbed;
    p.health -= hull;
    this.emit({ type: 'hurt', x: p.x, y: p.y, angle, amount, hull: hull > 0 });
    if (knockback) {
      this.breakCombo(Math.ceil(this.combo / 2));
      this.freeze = this.hitstop ? 4 : 0;
    }
    if (p.health <= 0) {
      p.health = 0;
      this.phase = 'dead';
      this.emit({ type: 'dead', x: p.x, y: p.y });
    }
  }

  private breakCombo(value: number): void {
    this.combo = Math.max(1, value);
    this.comboKills = 0;
    this.comboTimer = COMBO_TIME;
  }

  // --- Enemies ----------------------------------------------------------------------------------

  announce(kind: EnemyKind, elite: boolean, at: Vec, angle = 0): void {
    this.incoming.push({ kind, elite, x: at.x, y: at.y, angle, timer: INCOMING_TIME });
    this.emit({ type: 'incoming', x: at.x, y: at.y });
  }

  spawn(kind: EnemyKind, elite: boolean, x: number, y: number, angle: number): Enemy {
    const def = ENEMIES[kind];
    const health = def.health * this.rules.enemyHealth * (elite ? 2.4 : 1);
    const enemy: Enemy = {
      id: this.ids++,
      kind,
      elite,
      x,
      y,
      px: x,
      py: y,
      vx: 0,
      vy: 0,
      angle,
      radius: def.radius * (elite ? 1.25 : 1),
      health,
      maxHealth: health,
      mode: 'move',
      // A random first delay keeps a wave from firing all together.
      timer: def.cooldown * this.rng.range(0.3, 1),
      aim: angle,
      burst: 0,
      hitAge: 1,
      age: 0,
    };
    this.enemies.push(enemy);
    return enemy;
  }

  private stepIncoming(): void {
    for (const mark of this.incoming) {
      mark.timer -= DT;
      if (mark.timer <= 0) this.spawn(mark.kind, mark.elite, mark.x, mark.y, mark.angle);
    }
    sweep(this.incoming, (mark) => mark.timer <= 0);
  }

  private separateEnemies(): void {
    const list = this.enemies;
    for (let i = 0; i < list.length; i++) {
      const a = list[i]!;
      for (let j = i + 1; j < list.length; j++) {
        const b = list[j]!;
        const dx = b.x - a.x;
        const dy = b.y - a.y;
        const reach = a.radius + b.radius;
        const d2 = dx * dx + dy * dy;
        if (d2 >= reach * reach || d2 === 0) continue;
        const d = Math.sqrt(d2);
        const push = ((reach - d) / d) * 6;
        a.vx -= dx * push;
        a.vy -= dy * push;
        b.vx += dx * push;
        b.vy += dy * push;
      }
    }
  }

  private damageEnemy(enemy: Enemy, amount: number, angle: number): void {
    enemy.health -= amount;
    enemy.hitAge = 0;
    const weight = ENEMIES[enemy.kind].speed === 0 ? 0 : 420 / enemy.radius;
    enemy.vx += Math.cos(angle) * weight;
    enemy.vy += Math.sin(angle) * weight;
    if (enemy.health > 0) this.emit({ type: 'hit', x: enemy.x, y: enemy.y, angle });
    else this.kill(enemy);
  }

  private kill(enemy: Enemy): void {
    const def = ENEMIES[enemy.kind];
    this.kills++;
    this.comboKills++;
    this.comboTimer = COMBO_TIME;
    if (this.comboKills >= this.combo + 1 && this.combo < MAX_COMBO) {
      this.combo++;
      this.comboKills = 0;
    }
    const value = def.value * (enemy.elite ? 4 : 1);
    this.score += Math.round(value * 10 * this.combo * this.director.bonus);
    this.director.onKill(def.cost);
    this.dropData(enemy, value);
    if (enemy.kind === 'forker') {
      for (const side of [-1, 1]) {
        const a = enemy.angle + (side * Math.PI) / 2;
        const shard = this.spawn('shard', false, enemy.x, enemy.y, a);
        shard.vx = Math.cos(a) * 320;
        shard.vy = Math.sin(a) * 320;
      }
    }
    if (enemy.elite) this.freeze = this.hitstop ? 4 : 0;
    this.emit({
      type: 'kill',
      x: enemy.x,
      y: enemy.y,
      kind: enemy.kind,
      elite: enemy.elite,
      combo: this.combo,
    });
  }

  private dropData(enemy: Enemy, value: number): void {
    // The multiplier is applied to the drop, so collecting it in time is part of the reward.
    const total = value * (1 + (this.combo - 1) * 0.15) * this.director.bonus * this.stats.dataGain;
    const pieces = clamp(Math.round(value), 1, 6);
    for (let i = 0; i < pieces; i++) {
      const a = this.rng.range(0, TAU);
      const v = this.rng.range(40, 170);
      this.pickups.push({
        x: enemy.x,
        y: enemy.y,
        px: enemy.x,
        py: enemy.y,
        vx: Math.cos(a) * v,
        vy: Math.sin(a) * v,
        value: total / pieces,
        life: 9,
      });
    }
  }

  // --- Bullets and pickups ----------------------------------------------------------------------

  private stepBullets(world: World): void {
    const p = this.player;
    for (const b of this.bullets) {
      b.px = b.x;
      b.py = b.y;
      b.x += b.vx * DT;
      b.y += b.vy * DT;
      b.life -= DT;
      if (b.life <= 0) continue;
      if (sampleField(world, b.x, b.y) < b.radius * 0.3) {
        b.life = 0;
        this.emit({
          type: 'spark',
          x: b.x,
          y: b.y,
          angle: Math.atan2(-b.vy, -b.vx),
          hostile: b.hostile,
        });
        continue;
      }
      if (b.hostile) {
        const d = Math.hypot(b.x - p.x, b.y - p.y);
        if (d < SHIP_HITBOX + b.radius) {
          if (p.invulnerable > 0) continue;
          b.life = 0;
          this.hurt(b.damage, b.x - b.vx * DT, b.y - b.vy * DT);
          if (this.over()) return;
        } else if (!b.grazed && d < SHIP_HITBOX + b.radius + 16 && p.invulnerable === 0) {
          // Near misses keep the combo alive: dodging closely is worth it.
          b.grazed = true;
          this.comboTimer = COMBO_TIME;
          this.score += 5 * this.combo;
          this.emit({ type: 'graze', x: b.x, y: b.y });
        }
        continue;
      }
      for (const enemy of this.enemies) {
        if (enemy.health <= 0 || b.hit.includes(enemy.id)) continue;
        const reach = enemy.radius + b.radius;
        const dx = b.x - enemy.x;
        const dy = b.y - enemy.y;
        if (dx * dx + dy * dy >= reach * reach) continue;
        this.damageEnemy(enemy, b.damage, Math.atan2(b.vy, b.vx));
        b.hit.push(enemy.id);
        if (b.hit.length > b.pierce) {
          b.life = 0;
          break;
        }
      }
    }
    sweep(this.bullets, (b) => b.life <= 0);
    sweep(this.enemies, (e) => e.health <= 0);
  }

  private stepPickups(): void {
    const p = this.player;
    for (const item of this.pickups) {
      item.px = item.x;
      item.py = item.y;
      item.life -= DT;
      const dx = p.x - item.x;
      const dy = p.y - item.y;
      const d = Math.hypot(dx, dy);
      if (d < 26) {
        item.life = 0;
        this.data += item.value;
        this.emit({ type: 'pickup', x: item.x, y: item.y, value: item.value });
        continue;
      }
      if (d < this.stats.magnet) {
        const pull = (1 - d / this.stats.magnet) * 2600 + 500;
        item.vx += (dx / d) * pull * DT;
        item.vy += (dy / d) * pull * DT;
      }
      const drag = Math.exp(-3 * DT);
      item.vx *= drag;
      item.vy *= drag;
      item.x += item.vx * DT;
      item.y += item.vy * DT;
      if (this.world && sampleField(this.world, item.x, item.y) < 8) {
        const n = fieldNormal(this.world, item.x, item.y);
        item.x += n.x * 4;
        item.y += n.y * 4;
        item.vx += n.x * 40;
        item.vy += n.y * 40;
      }
    }
    sweep(this.pickups, (item) => item.life <= 0);
  }

  // --- Gate -------------------------------------------------------------------------------------

  private checkGate(): void {
    const p = this.player;
    const g = this.gate;
    if (!g || Math.hypot(p.x - g.x, p.y - g.y) > GATE_RADIUS) return;
    this.phase = 'warping';
    this.warp = WARP_TIME;
    // Loose data is collected on the way out, so leaving fast is not punished twice.
    for (const item of this.pickups) this.data += item.value;
    this.pickups = [];
    this.score += Math.round(100 * this.level * this.director.bonus);
    this.emit({ type: 'gate-enter', x: g.x, y: g.y });
  }

  /** 0 at the start of the jump, 1 when the ship is gone. */
  get warpProgress(): number {
    return this.phase === 'warping' ? 1 - this.warp / WARP_TIME : 0;
  }

  private stepWarp(): void {
    this.warp -= DT;
    const p = this.player;
    if (this.gate) {
      p.px = p.x;
      p.py = p.y;
      p.x += (this.gate.x - p.x) * 0.16;
      p.y += (this.gate.y - p.y) * 0.16;
      p.angle += DT * 9;
    }
    if (this.warp > 0) return;
    if (this.level >= MAX_LEVEL) {
      this.phase = 'won';
      this.emit({ type: 'won' });
      return;
    }
    this.data = Math.round(this.data);
    this.rerolls = 0;
    this.offers = rollOffers(this.rng, this.stats, this.level);
    this.phase = 'shop';
  }

  private over(): boolean {
    return this.phase !== 'playing';
  }
}

function newPlayer(): Player {
  return {
    x: 0,
    y: 0,
    px: 0,
    py: 0,
    vx: 0,
    vy: 0,
    angle: 0,
    speed: 0,
    thrust: 0,
    health: BASE_STATS.maxHealth,
    shield: BASE_STATS.maxShield,
    sinceHit: 0,
    invulnerable: 0,
    reload: 0,
    burstReload: 0,
    graceBounce: 0,
  };
}
