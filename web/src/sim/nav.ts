import type { Vec } from '../core/math';
import { nodeIndex, stepsFrom } from './world/field';
import type { Field } from './world/types';

/** Steps to the player from every node, so any number of enemies can find a way around walls. */
export class FlowField {
  private steps: Int32Array | null = null;

  update(field: Field, target: Vec): void {
    this.steps = stepsFrom(field, nodeIndex(field, target.x, target.y), 24);
  }

  /** Unit direction of the shortest way to the target, or null when there is none. */
  direction(field: Field, x: number, y: number): Vec | null {
    const steps = this.steps;
    if (!steps) return null;
    const { cols } = field;
    const i = nodeIndex(field, x, y);
    const cx = i % cols;
    const cy = Math.floor(i / cols);
    let best = steps[i]! >= 0 ? steps[i]! : Infinity;
    let bx = 0;
    let by = 0;
    // Looking two nodes away smooths the staircase of a 4-connected search.
    for (let dy = -2; dy <= 2; dy++) {
      for (let dx = -2; dx <= 2; dx++) {
        const nx = cx + dx;
        const ny = cy + dy;
        if (nx < 0 || ny < 0 || nx >= cols || ny >= cols) continue;
        const s = steps[ny * cols + nx]!;
        if (s < 0) continue;
        const score = s + Math.hypot(dx, dy) * 0.3;
        if (score < best) {
          best = score;
          bx = dx;
          by = dy;
        }
      }
    }
    const len = Math.hypot(bx, by);
    return len === 0 ? null : { x: bx / len, y: by / len };
  }
}
