import { GameAudio } from './audio/audio';
import { FixedStep } from './core/loop';
import { parseSeed } from './core/rng';
import { Controls } from './input/controls';
import type { Look } from './render/look';
import { levelLook } from './render/look';
import { Renderer } from './render/renderer';
import { Game, IDLE } from './sim/game';
import { MAX_LEVEL } from './sim/difficulty';
import { DEFAULTS, loadBest, loadSettings, saveBest, saveSettings } from './ui/storage';
import type { Settings } from './ui/storage';
import { Ui } from './ui/ui';
import { Worlds } from './worlds';

/** Touch fire needs no button while an enemy is within this distance. */
const AUTO_FIRE_RANGE = 640;
/** Seconds between the last frame of a run and its summary. */
const END_DELAY = 1.3;

/** Joins the parts. It owns the clock and the screens; the rules live in `Game`. */
export class App {
  game: Game;
  readonly renderer: Renderer;
  readonly audio = new GameAudio();
  readonly ui: Ui;
  private readonly controls: Controls;
  private readonly worlds = new Worlds();
  private readonly clock = new FixedStep();
  private settings: Settings;
  private last = 0;
  private endTimer = 0;
  private loading = false;

  constructor(
    canvas: HTMLCanvasElement,
    root: HTMLElement,
    private readonly seedText: string,
  ) {
    const calm = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    this.settings = loadSettings(calm ? { ...DEFAULTS, shake: 0.2 } : DEFAULTS);
    this.renderer = new Renderer(canvas);
    this.controls = new Controls(canvas);
    this.game = new Game(this.newSeed(seedText));
    this.ui = new Ui(
      root,
      {
        start: (seed) => this.start(seed),
        resume: () => this.resume(),
        pause: () => this.pause(),
        quit: () => this.quit(),
        retry: (same) => this.start(same ? String(this.game.seed) : ''),
        buy: (index) => this.shop(() => this.game.buy(index)),
        reroll: () => this.shop(() => this.game.reroll()),
        skip: () => this.shop(() => (this.game.skipShop(), true)),
        fullscreen: () => this.toggleFullscreen(),
        settings: (settings) => this.applySettings(settings),
      },
      this.settings,
    );
    this.applySettings(this.settings);
    this.controls.onTouch = () => this.ui.setTouch();
    if (window.matchMedia('(pointer: coarse)').matches) {
      this.controls.touch = true;
      this.ui.setTouch();
    }

    new ResizeObserver(() => this.renderer.resize()).observe(canvas);
    window.addEventListener('keydown', (e) => this.key(e));
    window.addEventListener('blur', () => this.pause());
    document.addEventListener('visibilitychange', () => {
      if (document.hidden) {
        this.pause();
        this.audio.suspend();
      } else {
        this.audio.resume();
      }
    });
    this.showTitle();
    requestAnimationFrame((t) => this.frame(t));
  }

  look(level: number): Look {
    return levelLook(this.game.seed, level);
  }

  private newSeed(text: string): number {
    return text.trim() ? parseSeed(text) : crypto.getRandomValues(new Uint32Array(1))[0]!;
  }

  private applySettings(settings: Settings): void {
    this.settings = settings;
    saveSettings(settings);
    this.audio.setVolumes(settings.music, settings.sfx);
    this.renderer.fx.shakeScale = settings.shake;
    this.game.hitstop = settings.shake > 0;
  }

  // --- Screens ----------------------------------------------------------------------------------

  private showTitle(): void {
    this.ui.showTitle(loadBest(), this.seedText);
    this.audio.playMenu();
    const { game } = this;
    void this.worlds.get(game.worldSpec()).then((world) => {
      if (this.ui.screen === 'title' && this.game === game)
        this.renderer.setWorld(world, this.look(game.level));
    });
  }

  private start(seedText: string): void {
    if (this.loading) return;
    this.audio.unlock();
    // An empty field keeps the map already visible behind the title.
    const fresh = this.ui.screen === 'title' && !this.game.world;
    if (seedText.trim() || !fresh) this.game = new Game(this.newSeed(seedText));
    this.game.hitstop = this.settings.shake > 0;
    this.endTimer = 0;
    void this.enterLevel();
  }

  private async enterLevel(): Promise<void> {
    const { game } = this;
    this.loading = true;
    const world = await this.worlds.get(game.worldSpec());
    this.loading = false;
    if (this.game !== game || game.phase !== 'waiting') return;
    this.renderer.setWorld(world, this.look(game.level));
    game.enter(world);
    this.dispatch();
    this.audio.playLevel(game.level);
    this.controls.release();
    this.clock.reset();
    this.ui.show('play');
    if (game.level < MAX_LEVEL) void this.worlds.get(game.worldSpec(game.level + 1));
  }

  private pause(): void {
    if (this.ui.screen !== 'play' || this.game.phase !== 'playing') return;
    this.controls.release();
    this.ui.showPause();
  }

  private resume(): void {
    if (this.ui.screen !== 'pause') return;
    this.audio.unlock();
    this.controls.release();
    this.clock.reset();
    this.ui.show('play');
  }

  private quit(): void {
    this.game = new Game(this.newSeed(''));
    this.showTitle();
  }

  private shop(action: () => boolean): void {
    const { game } = this;
    if (game.phase !== 'shop' || !this.ui.shopReady()) return;
    if (!action()) {
      this.audio.play('denied');
      return;
    }
    // Purchases happen between ticks, so their events are delivered here.
    this.dispatch();
    if (game.phase === 'shop') {
      this.audio.play('pickup');
      this.ui.showShop(game);
    } else {
      void this.enterLevel();
    }
  }

  private end(): void {
    const best = loadBest();
    const record = this.game.score > best;
    if (record) saveBest(this.game.score);
    this.ui.showEnd(this.game, Math.max(best, this.game.score), record);
  }

  private toggleFullscreen(): void {
    // Not available on iPhone; the game is playable without it.
    if (document.fullscreenElement) void document.exitFullscreen();
    else document.documentElement.requestFullscreen?.().catch(() => {});
  }

  private key(e: KeyboardEvent): void {
    if (e.repeat || e.target instanceof HTMLInputElement) return;
    const enter = e.code === 'Enter' && !(e.target instanceof HTMLButtonElement);
    if (e.code === 'KeyF') return this.toggleFullscreen();
    switch (this.ui.screen) {
      case 'title':
        if (enter) this.start(this.ui.seedText);
        break;
      case 'play':
        if (e.code === 'KeyP' || e.code === 'Escape') this.pause();
        break;
      case 'pause':
        if (e.code === 'KeyP' || e.code === 'Escape' || enter) this.resume();
        break;
      case 'shop': {
        const index = ['Digit1', 'Digit2', 'Digit3'].indexOf(e.code.replace('Numpad', 'Digit'));
        if (index >= 0) this.shop(() => this.game.buy(index));
        else if (e.code === 'KeyR') this.shop(() => this.game.reroll());
        else if (enter || e.code === 'Digit4' || e.code === 'Numpad4') {
          this.shop(() => (this.game.skipShop(), true));
        }
        break;
      }
      case 'end':
        if (enter) this.start('');
        break;
    }
  }

  // --- Loop -------------------------------------------------------------------------------------

  private frame(now: number): void {
    requestAnimationFrame((t) => this.frame(t));
    const seconds = this.last === 0 ? 0 : (now - this.last) / 1000;
    this.last = now;
    const { game } = this;
    if (this.ui.screen === 'play') {
      for (let ticks = this.clock.advance(seconds); ticks > 0; ticks--) {
        game.step(game.phase === 'playing' ? this.controls.read(this.autoFire()) : IDLE);
        this.dispatch();
      }
      this.ui.update(game);
      if (game.phase === 'shop') this.ui.showShop(game);
      if (game.phase === 'dead' || game.phase === 'won') {
        this.endTimer += seconds;
        if (this.endTimer > END_DELAY) this.end();
      }
    }
    const paused = this.ui.screen === 'pause';
    this.renderer.draw(game, seconds, this.clock.alpha, paused, this.controls.stickView);
  }

  private dispatch(): void {
    for (const event of this.game.events) {
      this.renderer.handle(event);
      this.audio.handle(event);
      if (event.type === 'hurt' && this.controls.touch) navigator.vibrate?.(event.hull ? 45 : 18);
    }
    this.game.events = [];
  }

  private autoFire(): boolean {
    if (!this.controls.touch || !this.settings.autoFire) return false;
    const { player, enemies } = this.game;
    return enemies.some((e) => Math.hypot(e.x - player.x, e.y - player.y) < AUTO_FIRE_RANGE);
  }
}
