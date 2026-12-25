import type { GameEvent } from '../sim/events';
import type { SoundName } from './synth';
import { renderSound, SAMPLE_RATE, SOUNDS } from './synth';
import { audioUrl, menuTrack, trackFor, VOICES } from './tracks';

/** Shortest time between two plays of the same sound, so a swarm does not become noise. */
const GAP: Partial<Record<SoundName, number>> = {
  shot: 0.05,
  hit: 0.05,
  kill: 0.04,
  pickup: 0.045,
  enemyShot: 0.06,
  graze: 0.08,
  incoming: 0.25,
};

/** Everything audible. Silent and harmless until `unlock` runs inside a user gesture. */
export class GameAudio {
  private ctx: AudioContext | null = null;
  private sfx!: GainNode;
  private music!: GainNode;
  private duck!: GainNode;
  private readonly element = new Audio();
  private readonly ogg = this.element.canPlayType('audio/ogg; codecs="vorbis"') !== '';
  private readonly buffers = new Map<SoundName, AudioBuffer>();
  private readonly voices = new Map<string, Promise<AudioBuffer | null>>();
  private readonly last = new Map<SoundName, number>();
  private wanted = '';
  private musicVolume = 0.6;
  private sfxVolume = 0.7;

  constructor() {
    this.element.loop = true;
    this.element.preload = 'auto';
  }

  /** Browsers only allow sound after a tap or a key press. */
  unlock(): void {
    if (this.ctx) {
      this.resume();
      return;
    }
    const ctx = new AudioContext();
    this.ctx = ctx;
    const out = ctx.createDynamicsCompressor();
    out.connect(ctx.destination);
    this.sfx = ctx.createGain();
    this.sfx.connect(out);
    this.duck = ctx.createGain();
    this.duck.connect(out);
    this.music = ctx.createGain();
    this.music.connect(this.duck);
    // Volume goes through the graph because iOS ignores `element.volume`.
    ctx.createMediaElementSource(this.element).connect(this.music);
    for (const name of Object.keys(SOUNDS) as SoundName[]) {
      const samples = renderSound(name);
      const buffer = ctx.createBuffer(1, samples.length, SAMPLE_RATE);
      buffer.copyToChannel(samples, 0);
      this.buffers.set(name, buffer);
    }
    this.applyVolumes();
    this.resume();
  }

  setVolumes(music: number, sfx: number): void {
    this.musicVolume = music;
    this.sfxVolume = sfx;
    this.applyVolumes();
  }

  private applyVolumes(): void {
    if (!this.ctx) return;
    this.music.gain.value = this.musicVolume * 0.6;
    this.sfx.gain.value = this.sfxVolume * 0.8;
  }

  playMenu(): void {
    this.playTrack(menuTrack(this.ogg));
  }

  playLevel(level: number): void {
    this.playTrack(trackFor(level, this.ogg));
  }

  private playTrack(name: string): void {
    if (this.wanted === name) return;
    this.wanted = name;
    this.element.src = audioUrl('music', name);
    this.startMusic();
  }

  private startMusic(): void {
    if (!this.ctx || !this.wanted) return;
    // Rejected when another track replaces this one or the tab is hidden: both are fine.
    this.element.play().catch(() => {});
  }

  suspend(): void {
    this.element.pause();
    void this.ctx?.suspend();
  }

  resume(): void {
    void this.ctx?.resume();
    this.startMusic();
  }

  play(name: SoundName, volume = 1, pitch = 1): void {
    const ctx = this.ctx;
    const buffer = this.buffers.get(name);
    if (!ctx || !buffer || this.sfxVolume === 0) return;
    if (ctx.currentTime - (this.last.get(name) ?? -1) < (GAP[name] ?? 0)) return;
    this.last.set(name, ctx.currentTime);
    const source = ctx.createBufferSource();
    source.buffer = buffer;
    source.playbackRate.value = pitch;
    const gain = ctx.createGain();
    gain.gain.value = volume;
    source.connect(gain).connect(this.sfx);
    source.start();
  }

  async voice(name: keyof typeof VOICES): Promise<void> {
    const ctx = this.ctx;
    if (!ctx || this.sfxVolume === 0) return;
    const file = VOICES[name];
    let loading = this.voices.get(file);
    if (!loading) {
      loading = fetch(audioUrl('voice', file))
        .then((r) => r.arrayBuffer())
        .then((data) => ctx.decodeAudioData(data))
        .catch(() => null);
      this.voices.set(file, loading);
    }
    const buffer = await loading;
    if (!buffer) return;
    const source = ctx.createBufferSource();
    source.buffer = buffer;
    source.connect(this.sfx);
    source.start();
    // The music steps back while someone is speaking.
    const g = this.duck.gain;
    g.cancelScheduledValues(ctx.currentTime);
    g.setTargetAtTime(0.4, ctx.currentTime, 0.05);
    g.setTargetAtTime(1, ctx.currentTime + buffer.duration, 0.25);
  }

  handle(e: GameEvent): void {
    switch (e.type) {
      case 'shot':
        return this.play('shot', 0.5);
      case 'enemy-shot':
        return this.play('enemyShot', 0.6);
      case 'windup':
        return this.play('windup', 0.8, e.kind === 'turret' ? 0.7 : 1);
      case 'laser':
        return this.play('laser');
      case 'hit':
        return this.play('hit', 0.6);
      case 'kill':
        // The pitch climbs with the combo, so a streak can be heard.
        return this.play(e.elite ? 'eliteKill' : 'kill', 0.9, 0.9 + e.combo * 0.05);
      case 'bounce':
        return this.play('bounce', 0.25 + 0.6 * Math.min(1, e.force));
      case 'hurt':
        return this.play('hurt', 1, e.hull ? 0.8 : 1.15);
      case 'shield-down':
        return this.play('shieldDown');
      case 'graze':
        return this.play('graze');
      case 'pickup':
        return this.play('pickup', 0.8);
      case 'incoming':
        return this.play('incoming', 0.7);
      case 'gate-open':
        return this.play('gateOpen');
      case 'bonus':
        return this.play('bonus');
      case 'enrage':
        return this.play('alarm');
      case 'gate-enter':
        this.play('warp');
        void this.voice('clear');
        return;
      case 'level-start':
        void this.voice('start');
        return;
      case 'buy':
        return this.play('buy');
      case 'dead':
        this.play('death');
        void this.voice('over');
        return;
      default:
    }
  }
}
