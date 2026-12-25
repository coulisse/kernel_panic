import { describe, expect, it } from 'vitest';
import { audioFiles } from '../scripts/audio-plugin.js';
import { renderSound, SOUNDS } from '../src/audio/synth';
import type { SoundName } from '../src/audio/synth';
import { LEVEL_TRACKS, MENU_TRACK, menuTrack, trackFor, VOICES } from '../src/audio/tracks';
import { stickInput } from '../src/input/controls';
import { MAX_LEVEL } from '../src/sim/difficulty';
import { DEFAULTS, parseSettings } from '../src/ui/storage';

describe('synthesized effects', () => {
  it.each(Object.keys(SOUNDS) as SoundName[])('%s is audible, bounded and repeatable', (name) => {
    const a = renderSound(name);
    const peak = a.reduce((m, v) => Math.max(m, Math.abs(v)), 0);
    expect(a.every(Number.isFinite)).toBe(true);
    expect(peak).toBeGreaterThan(0.05);
    expect(peak).toBeLessThanOrEqual(1);
    // A sound that does not end near zero clicks.
    expect(Math.abs(a.at(-1)!)).toBeLessThan(0.05);
    expect(renderSound(name)).toEqual(a);
  });
});

describe('original audio', () => {
  it('refers only to files that exist, and uses all the music', () => {
    const served = [...audioFiles().keys()];
    const music = [MENU_TRACK, ...LEVEL_TRACKS].map((n) => `audio/music/${n}`);
    expect(music.sort()).toEqual(served.filter((n) => n.startsWith('audio/music/')).sort());
    for (const voice of Object.values(VOICES)) expect(served).toContain(`audio/voice/${voice}`);
  });

  it('has a track for every level, with or without OGG support', () => {
    for (let level = 1; level <= MAX_LEVEL; level++) {
      expect(trackFor(level, true)).toBeTruthy();
      expect(trackFor(level, false)).toMatch(/\.mp3$/);
    }
    expect(menuTrack(false)).toMatch(/\.mp3$/);
  });
});

describe('touch stick', () => {
  it('ignores a resting thumb, turns with a small push and flies with a full one', () => {
    expect(stickInput(0.05, 0.05)).toEqual({ heading: null, thrust: false });
    expect(stickInput(0.3, 0)).toEqual({ heading: 0, thrust: false });
    const full = stickInput(0, 1);
    expect(full.heading).toBeCloseTo(Math.PI / 2);
    expect(full.thrust).toBe(true);
  });
});

describe('settings', () => {
  it('survives missing, broken and out-of-range data', () => {
    for (const text of [null, '', '{', 'null', '[]', '{"music":7,"autoFire":"yes"}']) {
      expect(parseSettings(text)).toEqual(DEFAULTS);
    }
    expect(parseSettings('{"music":0,"shake":0.5,"autoFire":false}')).toEqual({
      ...DEFAULTS,
      music: 0,
      shake: 0.5,
      autoFire: false,
    });
  });
});
