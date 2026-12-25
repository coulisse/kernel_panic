import { lerp, TAU } from '../../core/math';
import { Rng } from '../../core/rng';

const fade = (t: number): number => t * t * t * (t * (t * 6 - 15) + 10);

/** Seeded 2D gradient noise, two octaves, roughly in -1..1. */
export function makeNoise(seed: number): (x: number, y: number) => number {
  const rng = new Rng(seed);
  const perm = rng.shuffle(Array.from({ length: 256 }, (_, i) => i));
  const gx = perm.map((_, i) => Math.cos((i / 256) * TAU));
  const gy = perm.map((_, i) => Math.sin((i / 256) * TAU));
  const corner = (ix: number, iy: number, dx: number, dy: number): number => {
    const h = perm[(perm[ix & 255]! + iy) & 255]!;
    return gx[h]! * dx + gy[h]! * dy;
  };
  const octave = (x: number, y: number): number => {
    const ix = Math.floor(x);
    const iy = Math.floor(y);
    const fx = x - ix;
    const fy = y - iy;
    const u = fade(fx);
    return lerp(
      lerp(corner(ix, iy, fx, fy), corner(ix + 1, iy, fx - 1, fy), u),
      lerp(corner(ix, iy + 1, fx, fy - 1), corner(ix + 1, iy + 1, fx - 1, fy - 1), u),
      fade(fy),
    );
  };
  return (x, y) => octave(x, y) * 1.3 + octave(x * 2.1 + 31.7, y * 2.1 - 12.3) * 0.45;
}
