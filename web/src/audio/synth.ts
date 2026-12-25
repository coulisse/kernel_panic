import { mixSeed, Rng } from '../core/rng';

/** Sound effects are formulas: the same name always renders the same samples. */
export const SAMPLE_RATE = 32000;

interface Layer {
  wave: 'sine' | 'square' | 'saw' | 'noise';
  /** Start and end pitch in Hz; for noise, how often the value changes. */
  from: number;
  to: number;
  gain: number;
  /** Seconds. */
  at?: number;
  length: number;
  attack?: number;
  /** Higher values fade sooner. */
  decay?: number;
}

export const SOUNDS = {
  shot: [
    { wave: 'square', from: 1150, to: 260, gain: 0.3, length: 0.09, decay: 3 },
    { wave: 'noise', from: 9000, to: 3000, gain: 0.18, length: 0.03, decay: 3 },
  ],
  enemyShot: [{ wave: 'saw', from: 420, to: 160, gain: 0.32, length: 0.14, decay: 2.5 }],
  windup: [{ wave: 'square', from: 300, to: 900, gain: 0.3, length: 0.32, attack: 0.1, decay: 1 }],
  laser: [
    { wave: 'saw', from: 1500, to: 90, gain: 0.35, length: 0.34, decay: 1.5 },
    { wave: 'noise', from: 7000, to: 900, gain: 0.25, length: 0.3, decay: 2 },
  ],
  hit: [{ wave: 'square', from: 700, to: 420, gain: 0.22, length: 0.045, decay: 2 }],
  kill: [
    { wave: 'noise', from: 6500, to: 500, gain: 0.5, length: 0.32, decay: 3 },
    { wave: 'square', from: 260, to: 45, gain: 0.35, length: 0.24, decay: 2.5 },
  ],
  eliteKill: [
    { wave: 'noise', from: 5000, to: 200, gain: 0.6, length: 0.7, decay: 3 },
    { wave: 'saw', from: 300, to: 28, gain: 0.45, length: 0.6, decay: 2 },
    { wave: 'square', from: 900, to: 1800, gain: 0.12, at: 0.06, length: 0.3, decay: 2 },
  ],
  bounce: [
    { wave: 'sine', from: 210, to: 70, gain: 0.7, length: 0.13, decay: 3 },
    { wave: 'noise', from: 2600, to: 900, gain: 0.2, length: 0.06, decay: 3 },
  ],
  hurt: [
    { wave: 'saw', from: 330, to: 60, gain: 0.5, length: 0.3, decay: 2 },
    { wave: 'noise', from: 3500, to: 600, gain: 0.4, length: 0.22, decay: 2.5 },
  ],
  shieldDown: [
    { wave: 'square', from: 880, to: 440, gain: 0.3, length: 0.12, decay: 1 },
    { wave: 'square', from: 660, to: 220, gain: 0.3, at: 0.13, length: 0.22, decay: 1.5 },
  ],
  graze: [{ wave: 'sine', from: 2100, to: 2700, gain: 0.2, length: 0.05, decay: 2 }],
  pickup: [
    { wave: 'square', from: 990, to: 990, gain: 0.14, length: 0.04, decay: 1 },
    { wave: 'square', from: 1480, to: 1480, gain: 0.14, at: 0.04, length: 0.07, decay: 2 },
  ],
  incoming: [
    { wave: 'sine', from: 160, to: 520, gain: 0.3, length: 0.3, attack: 0.15, decay: 1.5 },
  ],
  gateOpen: [
    { wave: 'square', from: 392, to: 392, gain: 0.2, length: 0.14, decay: 1 },
    { wave: 'square', from: 523, to: 523, gain: 0.2, at: 0.12, length: 0.14, decay: 1 },
    { wave: 'square', from: 784, to: 784, gain: 0.24, at: 0.24, length: 0.4, decay: 2 },
    { wave: 'sine', from: 196, to: 392, gain: 0.35, length: 0.64, decay: 1 },
  ],
  warp: [
    { wave: 'sine', from: 180, to: 1900, gain: 0.4, length: 0.55, attack: 0.1, decay: 0.8 },
    { wave: 'noise', from: 1200, to: 9000, gain: 0.2, length: 0.55, attack: 0.3, decay: 1 },
  ],
  bonus: [
    { wave: 'square', from: 659, to: 659, gain: 0.18, length: 0.08, decay: 1 },
    { wave: 'square', from: 988, to: 988, gain: 0.2, at: 0.08, length: 0.2, decay: 2 },
  ],
  alarm: [
    { wave: 'saw', from: 440, to: 440, gain: 0.3, length: 0.18, decay: 0.5 },
    { wave: 'saw', from: 330, to: 330, gain: 0.3, at: 0.2, length: 0.18, decay: 0.5 },
    { wave: 'saw', from: 440, to: 440, gain: 0.3, at: 0.4, length: 0.25, decay: 1 },
  ],
  buy: [
    { wave: 'square', from: 523, to: 1046, gain: 0.22, length: 0.1, decay: 1 },
    { wave: 'square', from: 1318, to: 1318, gain: 0.2, at: 0.1, length: 0.18, decay: 2 },
  ],
  denied: [{ wave: 'square', from: 150, to: 110, gain: 0.3, length: 0.16, decay: 1 }],
  death: [
    { wave: 'noise', from: 6000, to: 90, gain: 0.6, length: 1.1, decay: 2 },
    { wave: 'saw', from: 520, to: 24, gain: 0.5, length: 1, decay: 1.4 },
  ],
} satisfies Record<string, Layer[]>;

export type SoundName = keyof typeof SOUNDS;

export function renderSound(name: SoundName): Float32Array<ArrayBuffer> {
  const layers: Layer[] = SOUNDS[name];
  const seconds = Math.max(...layers.map((l) => (l.at ?? 0) + l.length));
  const out = new Float32Array(Math.ceil(seconds * SAMPLE_RATE));
  layers.forEach((layer, index) => {
    const rng = new Rng(mixSeed(name.length * 131 + name.charCodeAt(0), index));
    const start = Math.floor((layer.at ?? 0) * SAMPLE_RATE);
    const count = Math.floor(layer.length * SAMPLE_RATE);
    const attack = Math.max(0.002, layer.attack ?? 0);
    let phase = 0;
    let held = 0;
    for (let i = 0; i < count; i++) {
      const t = i / count;
      // Pitch slides in octaves, which is how a slide is heard.
      const pitch = layer.from * (layer.to / layer.from) ** t;
      phase += pitch / SAMPLE_RATE;
      if (phase >= 1) {
        phase -= Math.floor(phase);
        held = rng.range(-1, 1);
      }
      let v = held;
      if (layer.wave === 'sine') v = Math.sin(phase * Math.PI * 2);
      else if (layer.wave === 'square') v = phase < 0.5 ? 0.7 : -0.7;
      else if (layer.wave === 'saw') v = phase * 2 - 1;
      const rise = Math.min(1, i / SAMPLE_RATE / attack);
      out[start + i]! += v * layer.gain * rise * (1 - t) ** (layer.decay ?? 1);
    }
  });
  // Rounds off peaks of overlapping layers instead of clipping them.
  for (let i = 0; i < out.length; i++) out[i] = Math.tanh(out[i]!);
  return out;
}
