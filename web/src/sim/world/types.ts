import type { Vec } from '../../core/math';

export const WORLD_KINDS = ['curves', 'square', 'hex', 'diamonds', 'voronoi', 'bubble'] as const;
export type WorldKind = (typeof WORLD_KINDS)[number];

export interface WorldSpec {
  kind: WorldKind;
  seed: number;
  /** Side of the square map, in world units. */
  size: number;
  /** Target share of the map that can be flown through, 0..1. */
  openness: number;
  /** Size of walls and rooms, in world units. */
  feature: number;
}

/** Point on a wall with the direction that leads away from it. */
export interface WallAnchor extends Vec {
  nx: number;
  ny: number;
}

/**
 * A generated map. `dist` is sampled on a grid of `cols` x `cols` nodes, `cell` units apart:
 * positive values are the distance to the closest wall, negative values are inside a wall.
 * Collisions, navigation and drawing all read this one field, so they cannot disagree.
 */
export interface World {
  spec: WorldSpec;
  cell: number;
  cols: number;
  dist: Float32Array;
  spawn: Vec;
  gate: Vec;
  enemySpawns: Vec[];
  anchors: WallAnchor[];
  attempts: number;
  fallback: boolean;
}

export type Field = Pick<World, 'cell' | 'cols' | 'dist'>;

export const CELL = 16;
/** Room the ship and most enemies need around their centre. */
export const CLEARANCE = 30;
