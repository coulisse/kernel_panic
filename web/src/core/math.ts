export const TAU = Math.PI * 2;

export interface Vec {
  x: number;
  y: number;
}

export const clamp = (v: number, lo: number, hi: number): number => (v < lo ? lo : v > hi ? hi : v);
export const lerp = (a: number, b: number, t: number): number => a + (b - a) * t;

export function approach(v: number, target: number, step: number): number {
  return v < target ? Math.min(target, v + step) : Math.max(target, v - step);
}

/** Signed shortest rotation from `a` to `b`, in (-PI, PI]. */
export function angleDelta(a: number, b: number): number {
  let d = (b - a) % TAU;
  if (d > Math.PI) d -= TAU;
  if (d <= -Math.PI) d += TAU;
  return d;
}

export const lerpAngle = (a: number, b: number, t: number): number => a + angleDelta(a, b) * t;

/** Removes every item matching `dead` in place, without keeping order. */
export function sweep<T>(items: T[], dead: (item: T) => boolean): void {
  for (let i = items.length - 1; i >= 0; i--) {
    if (dead(items[i]!)) {
      items[i] = items[items.length - 1]!;
      items.pop();
    }
  }
}
