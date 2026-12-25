import { DT } from '../core/loop';
import { angleDelta, clamp } from '../core/math';
import type { Enemy } from './entities';
import { ENEMIES, LASER_TIME, LASER_WIDTH, SHIP_HITBOX, SHIP_RADIUS } from './entities';
import type { Game } from './game';
import { fieldNormal, lineOfSight, raycast, sampleField } from './world/field';
import type { World } from './world/types';

const DASH_SPEED = 760;
const DASH_TIME = 0.5;
const SPIRAL_SHOTS = 16;
const SPIRAL_GAP = 0.055;
const BULLET_SPEED = 250;
const BULLET_DAMAGE = 13;
const LASER_DAMAGE = 30;

export function updateEnemy(game: Game, e: Enemy, world: World): void {
  const def = ENEMIES[e.kind];
  const haste = game.rules.enemySpeed * (e.elite ? 1.2 : 1) * (game.director.enraged ? 1.35 : 1);
  e.px = e.x;
  e.py = e.y;
  e.hitAge += DT;
  e.age += DT;
  e.timer -= DT * (e.mode === 'windup' ? 1 : haste);

  const p = game.player;
  const dx = p.x - e.x;
  const dy = p.y - e.y;
  const distance = Math.hypot(dx, dy) || 1;
  const toPlayer = Math.atan2(dy, dx);

  if (e.mode === 'move') {
    if (def.speed > 0) steer(game, e, world, distance, toPlayer, haste);
    const armed = def.cooldown > 0 && e.timer <= 0 && distance < def.range;
    // Checking the sight line stops enemies from shooting at the wall in front of them.
    if (armed && lineOfSight(world, e, p, 6)) {
      e.mode = 'windup';
      e.timer = def.windup;
      e.aim = toPlayer;
      game.emit({ type: 'windup', x: e.x, y: e.y, kind: e.kind });
    }
  } else if (e.mode === 'windup') {
    slow(e);
    // The aim follows the player at first, then locks: that is the moment to dodge.
    if (e.timer > def.windup * 0.4) e.aim = toPlayer;
    e.angle += clamp(angleDelta(e.angle, e.aim), -9 * DT, 9 * DT);
    if (e.timer <= 0) startAttack(game, e);
  } else {
    attack(game, e, world);
  }

  if (def.speed > 0) move(e, world);
  if (distance < e.radius + SHIP_RADIUS - 4) {
    const damage = def.touch * game.rules.enemyDamage * (e.elite ? 1.3 : 1);
    game.hurt(damage, e.x, e.y);
    e.vx -= Math.cos(toPlayer) * 160;
    e.vy -= Math.sin(toPlayer) * 160;
  }
}

function steer(
  game: Game,
  e: Enemy,
  world: World,
  distance: number,
  toPlayer: number,
  haste: number,
): void {
  const def = ENEMIES[e.kind];
  let dirX = Math.cos(toPlayer);
  let dirY = Math.sin(toPlayer);
  const direct = distance < 700 && lineOfSight(world, e, game.player, e.radius);
  if (direct) {
    const shooter = e.kind === 'spammer' || e.kind === 'spinner';
    if (shooter && distance < 300) {
      // Shooters circle at a distance instead of ramming.
      const side = e.id % 2 === 0 ? 1 : -1;
      const back = distance < 210 ? -0.8 : 0;
      const [cx, cy] = [dirX, dirY];
      dirX = cx * back - cy * side;
      dirY = cy * back + cx * side;
    } else if (e.kind === 'drone' || e.kind === 'shard') {
      // A little weaving, different for each one, keeps a swarm from collapsing into a line.
      const a = toPlayer + Math.sin(e.age * 3 + e.id) * 0.5;
      dirX = Math.cos(a);
      dirY = Math.sin(a);
    }
  } else {
    const way = game.flow.direction(world, e.x, e.y);
    if (way) {
      dirX = way.x;
      dirY = way.y;
    }
  }
  const max = def.speed * haste;
  e.vx += dirX * def.accel * DT;
  e.vy += dirY * def.accel * DT;
  const speed = Math.hypot(e.vx, e.vy);
  if (speed > max) {
    // Bleeding the excess off gradually keeps knockback visible.
    const k = Math.max(max / speed, 1 - 6 * DT);
    e.vx *= k;
    e.vy *= k;
  }
  const facing = direct ? toPlayer : Math.atan2(e.vy, e.vx);
  e.angle += clamp(angleDelta(e.angle, facing), -7 * DT, 7 * DT);
}

function slow(e: Enemy): void {
  const k = Math.exp(-6 * DT);
  e.vx *= k;
  e.vy *= k;
}

function move(e: Enemy, world: World): void {
  e.x += e.vx * DT;
  e.y += e.vy * DT;
  const d = sampleField(world, e.x, e.y);
  if (d >= e.radius) return;
  const n = fieldNormal(world, e.x, e.y);
  e.x += n.x * (e.radius - d);
  e.y += n.y * (e.radius - d);
  const into = -(e.vx * n.x + e.vy * n.y);
  if (into > 0) {
    e.vx += n.x * into * 1.2;
    e.vy += n.y * into * 1.2;
  }
}

function startAttack(game: Game, e: Enemy): void {
  e.mode = 'attack';
  e.burst = 0;
  switch (e.kind) {
    case 'dart':
      e.timer = DASH_TIME;
      e.vx = Math.cos(e.aim) * DASH_SPEED;
      e.vy = Math.sin(e.aim) * DASH_SPEED;
      break;
    case 'spammer': {
      const n = e.elite ? 7 : 4;
      for (let i = 0; i < n; i++) shoot(game, e, e.aim + (i - (n - 1) / 2) * 0.24);
      finish(e);
      break;
    }
    case 'spinner':
      e.timer = SPIRAL_GAP;
      break;
    case 'turret':
      e.timer = LASER_TIME;
      game.emit({ type: 'laser', x: e.x, y: e.y });
      break;
    default:
      finish(e);
  }
}

function attack(game: Game, e: Enemy, world: World): void {
  if (e.kind === 'spinner') {
    slow(e);
    e.angle += 5 * DT;
    if (e.timer > 0) return;
    const a = e.aim + e.burst * 0.47;
    shoot(game, e, a);
    if (e.elite) shoot(game, e, a + Math.PI);
    e.burst++;
    e.timer = SPIRAL_GAP;
    if (e.burst >= SPIRAL_SHOTS) finish(e);
    return;
  }
  if (e.kind === 'turret') {
    const p = game.player;
    const length = laserLength(world, e);
    const cos = Math.cos(e.aim);
    const sin = Math.sin(e.aim);
    const along = clamp((p.x - e.x) * cos + (p.y - e.y) * sin, 0, length);
    const off = Math.hypot(p.x - e.x - cos * along, p.y - e.y - sin * along);
    if (off < LASER_WIDTH + SHIP_HITBOX) {
      game.hurt(LASER_DAMAGE * game.rules.enemyDamage, e.x + cos * along, e.y + sin * along);
    }
  }
  if (e.timer <= 0) finish(e);
}

export const laserLength = (world: World, e: Enemy): number =>
  // Starts a little off the wall the turret is mounted on.
  20 + raycast(world, e.x + Math.cos(e.aim) * 20, e.y + Math.sin(e.aim) * 20, e.aim, 1400);

function finish(e: Enemy): void {
  e.mode = 'move';
  e.timer = ENEMIES[e.kind].cooldown;
}

function shoot(game: Game, e: Enemy, angle: number): void {
  const x = e.x + Math.cos(angle) * (e.radius + 6);
  const y = e.y + Math.sin(angle) * (e.radius + 6);
  game.addBullet({
    x,
    y,
    angle,
    speed: BULLET_SPEED * game.rules.bulletSpeed,
    damage: BULLET_DAMAGE * game.rules.enemyDamage,
    radius: 7,
    hostile: true,
  });
  game.emit({ type: 'enemy-shot', x, y });
}
