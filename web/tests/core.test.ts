import { describe, expect, it } from 'vitest';
import { DT, FixedStep } from '../src/core/loop';
import { angleDelta, approach, sweep } from '../src/core/math';
import { mixSeed, parseSeed, Rng } from '../src/core/rng';

describe('Rng', () => {
  it('repeats the same sequence for the same seed', () => {
    const a = new Rng(42);
    const b = new Rng(42);
    expect(Array.from({ length: 50 }, () => a.next())).toEqual(
      Array.from({ length: 50 }, () => b.next()),
    );
  });

  it('stays in range and covers both ends of an integer range', () => {
    const rng = new Rng(7);
    const seen = new Set(Array.from({ length: 500 }, () => rng.int(1, 4)));
    expect([...seen].sort()).toEqual([1, 2, 3, 4]);
  });

  it('gives different seeds to neighbouring levels', () => {
    const seeds = new Set(Array.from({ length: 1000 }, (_, i) => mixSeed(1, i)));
    expect(seeds.size).toBe(1000);
  });

  it('parses numeric and textual seeds', () => {
    expect(parseSeed(' 1234 ')).toBe(1234);
    expect(parseSeed('panic')).toBe(parseSeed('panic'));
    expect(parseSeed('panic')).not.toBe(parseSeed('kernel'));
  });
});

describe('math', () => {
  it('takes the short way around the circle', () => {
    expect(angleDelta(3, -3)).toBeCloseTo(Math.PI * 2 - 6);
    expect(angleDelta(0.1, -0.1)).toBeCloseTo(-0.2);
  });

  it('never overshoots when approaching a target', () => {
    expect(approach(0, 1, 5)).toBe(1);
    expect(approach(3, 1, 0.5)).toBe(2.5);
  });

  it('sweeps matching items', () => {
    const items = [1, 2, 3, 4, 5, 6];
    sweep(items, (n) => n % 2 === 0);
    expect(items.sort()).toEqual([1, 3, 5]);
  });
});

describe('FixedStep', () => {
  it('runs 60 ticks per second whatever the frame rate', () => {
    for (const fps of [30, 60, 90, 144]) {
      const step = new FixedStep();
      let ticks = 0;
      for (let i = 0; i < fps * 2; i++) ticks += step.advance(1 / fps);
      expect(Math.abs(ticks - 120)).toBeLessThanOrEqual(1);
    }
  });

  it('drops time after a long stall', () => {
    const step = new FixedStep(5);
    expect(step.advance(3)).toBe(5);
    expect(step.advance(DT)).toBeLessThanOrEqual(2);
  });
});
