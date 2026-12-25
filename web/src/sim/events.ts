import type { EnemyKind } from './entities';

/** What happened during a tick. Drawing and audio react to these and never change the state. */
export type GameEvent =
  | { type: 'shot'; x: number; y: number; angle: number }
  | { type: 'enemy-shot'; x: number; y: number }
  | { type: 'windup'; x: number; y: number; kind: EnemyKind }
  | { type: 'laser'; x: number; y: number }
  | { type: 'spark'; x: number; y: number; angle: number; hostile: boolean }
  | { type: 'hit'; x: number; y: number; angle: number }
  | { type: 'kill'; x: number; y: number; kind: EnemyKind; elite: boolean; combo: number }
  | { type: 'bounce'; x: number; y: number; nx: number; ny: number; force: number }
  | { type: 'hurt'; x: number; y: number; angle: number; amount: number; hull: boolean }
  | { type: 'shield-down' }
  | { type: 'graze'; x: number; y: number }
  | { type: 'pickup'; x: number; y: number; value: number }
  | { type: 'incoming'; x: number; y: number }
  | { type: 'wave'; wave: number }
  | { type: 'gate-open'; x: number; y: number }
  | { type: 'bonus'; bonus: number }
  | { type: 'enrage' }
  | { type: 'gate-enter'; x: number; y: number }
  | { type: 'level-start'; level: number }
  | { type: 'buy'; id: string }
  | { type: 'dead'; x: number; y: number }
  | { type: 'won' };
