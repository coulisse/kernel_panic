import { nodeIndex, sampleField, stepsFrom } from './field';
import type { World } from './types';
import { CLEARANCE } from './types';

/** Returns every rule the map breaks; an empty list means it can be played. */
export function validateWorld(world: World): string[] {
  const problems: string[] = [];
  const steps = stepsFrom(world, nodeIndex(world, world.spawn.x, world.spawn.y), CLEARANCE);
  const stepsTo = (p: { x: number; y: number }): number => steps[nodeIndex(world, p.x, p.y)]!;

  if (sampleField(world, world.spawn.x, world.spawn.y) < 70) problems.push('spawn is too tight');
  if (sampleField(world, world.gate.x, world.gate.y) < 70) problems.push('gate is too tight');
  if (stepsTo(world.gate) < 0) problems.push('gate is unreachable');
  else if (stepsTo(world.gate) * world.cell < world.spec.size * 0.5) {
    problems.push('gate is too close to the spawn');
  }
  if (world.enemySpawns.length < 14) problems.push('too few enemy spawns');
  if (world.enemySpawns.some((p) => stepsTo(p) < 0)) problems.push('unreachable enemy spawn');

  let open = 0;
  let stranded = 0;
  for (let i = 0; i < world.dist.length; i++) {
    if (world.dist[i]! > 0) open++;
    if (world.dist[i]! > CLEARANCE && steps[i]! < 0) stranded++;
  }
  const share = open / world.dist.length;
  if (share < 0.34) problems.push('map is too closed');
  if (share > 0.93) problems.push('map is too empty');
  // Narrow bays may stay out of reach, but never a meaningful part of the map.
  if (stranded > open * 0.03) problems.push('map is split');
  return problems;
}
