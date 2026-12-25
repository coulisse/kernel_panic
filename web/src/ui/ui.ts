import { pixelArt, pixelText, SKULL, textWidth } from '../render/pixels';
import type { Game } from '../sim/game';
import { MAX_LEVEL } from '../sim/difficulty';
import { rerollPrice } from '../sim/shop';
import type { Settings } from './storage';

export type Screen = 'title' | 'play' | 'pause' | 'shop' | 'end';

export interface UiActions {
  start: (seed: string) => void;
  resume: () => void;
  pause: () => void;
  quit: () => void;
  retry: (sameSeed: boolean) => void;
  buy: (index: number) => void;
  reroll: () => void;
  skip: () => void;
  fullscreen: () => void;
  settings: (settings: Settings) => void;
}

type Child = Node | string;

function el<K extends keyof HTMLElementTagNameMap>(
  tag: K,
  className = '',
  ...children: Child[]
): HTMLElementTagNameMap[K] {
  const node = document.createElement(tag);
  if (className) node.className = className;
  node.append(...children);
  return node;
}

function button(className: string, onClick: () => void, ...children: Child[]): HTMLButtonElement {
  const node = el('button', className, ...children);
  node.type = 'button';
  node.addEventListener('click', onClick);
  return node;
}

/** Writes to the page only when a value changed: the HUD is refreshed on every frame. */
class Live {
  private last = '';
  constructor(
    private readonly node: HTMLElement,
    private readonly write: (node: HTMLElement, value: string) => void = (n, v) => {
      n.textContent = v;
    },
  ) {}
  set(value: string): void {
    if (value === this.last) return;
    this.last = value;
    this.write(this.node, value);
  }
}

const width = (node: HTMLElement, value: string): void => {
  node.style.transform = `scaleX(${value})`;
};

export class Ui {
  screen: Screen = 'title';
  /** What the player typed in the seed field. */
  seedText = '';
  /** Guards the shop from taps that were meant to be shots. */
  private shopSince = 0;
  private readonly panels: Record<Exclude<Screen, 'play'>, HTMLElement>;
  private readonly hud: HTMLElement;
  private readonly live: Record<string, Live> = {};
  private readonly comboBox: HTMLElement;

  constructor(
    private readonly root: HTMLElement,
    private readonly actions: UiActions,
    private settings: Settings,
  ) {
    this.comboBox = el('div', 'combo');
    this.hud = this.buildHud();
    this.panels = {
      title: el('section', 'panel title'),
      pause: el('section', 'panel pause'),
      shop: el('section', 'panel shop'),
      end: el('section', 'panel end'),
    };
    root.append(this.hud, ...Object.values(this.panels));
    this.buildPause();
  }

  setTouch(): void {
    this.root.classList.add('touch');
  }

  show(screen: Screen): void {
    this.screen = screen;
    // A focused button would otherwise be pressed again by the fire key.
    if (document.activeElement instanceof HTMLElement) document.activeElement.blur();
    this.hud.hidden = screen !== 'play' && screen !== 'pause';
    for (const [name, panel] of Object.entries(this.panels)) panel.hidden = name !== screen;
  }

  // --- HUD --------------------------------------------------------------------------------------

  private bar(name: string, label: string): HTMLElement {
    const fill = el('i');
    const value = el('b');
    this.live[name] = new Live(fill, width);
    this.live[`${name}Text`] = new Live(value);
    return el('div', `bar ${name}`, el('span', '', label), el('div', 'track', fill), value);
  }

  private text(name: string, className: string): HTMLElement {
    const node = el('div', className);
    this.live[name] = new Live(node);
    return node;
  }

  private buildHud(): HTMLElement {
    const charge = el('i');
    this.live.charge = new Live(charge, width);
    this.live.combo = new Live(this.comboBox);
    const fuse = el('i');
    this.live.fuse = new Live(fuse, width);
    const pause = button('pause-button', () => this.actions.pause(), 'II');
    pause.setAttribute('aria-label', 'Pause');
    return el(
      'div',
      'hud',
      el(
        'div',
        'status',
        this.bar('shield', 'SHIELD'),
        this.bar('hull', 'HULL'),
        this.text('data', 'data'),
      ),
      el(
        'div',
        'goal',
        this.text('level', 'level'),
        el('div', 'track charge', charge),
        this.text('hint', 'hint'),
      ),
      el(
        'div',
        'points',
        this.text('score', 'score'),
        this.comboBox,
        el('div', 'track fuse', fuse),
      ),
      pause,
    );
  }

  update(game: Game): void {
    const { player: p, stats: s, director: d } = game;
    const { live } = this;
    live.shield!.set((p.shield / s.maxShield).toFixed(3));
    live.shieldText!.set(String(Math.ceil(p.shield)));
    live.hull!.set((p.health / s.maxHealth).toFixed(3));
    live.hullText!.set(String(Math.ceil(p.health)));
    live.data!.set(`DATA ${Math.floor(game.data)}`);
    live.level!.set(`LEVEL ${game.level}/${MAX_LEVEL}`);
    live.charge!.set(game.gate ? '1' : (d.charge || 0).toFixed(3));
    live.hint!.set(
      game.gate
        ? `GATE OPEN  x${d.bonus.toFixed(2)}`
        : `CLEAR ${Math.floor((d.charge || 0) * 100)}%`,
    );
    live.score!.set(String(game.score));
    live.combo!.set(game.combo > 1 ? `x${game.combo}` : '');
    live.fuse!.set(game.combo > 1 ? Math.max(0, game.comboTimer / 3).toFixed(2) : '0');
    this.hud.classList.toggle('open', game.gate !== null);
    this.hud.classList.toggle('danger', p.health < s.maxHealth * 0.3 && p.shield <= 0);
  }

  // --- Screens ----------------------------------------------------------------------------------

  showTitle(best: number, seed: string): void {
    const input = el('input');
    input.type = 'text';
    input.value = this.seedText = seed;
    input.addEventListener('input', () => (this.seedText = input.value));
    input.placeholder = 'random';
    input.maxLength = 24;
    input.autocomplete = 'off';
    input.spellcheck = false;
    const start = (): void => this.actions.start(input.value);
    input.addEventListener('keydown', (e) => {
      if (e.key !== 'Enter') return;
      // The page-wide Enter shortcut would start the run a second time.
      e.stopPropagation();
      start();
    });
    this.panels.title.replaceChildren(
      logo(),
      el('p', 'tagline', 'Clear the processes. Reach the gate. Get greedy at your own risk.'),
      button('main', start, 'START'),
      el('p', 'best', best > 0 ? `BEST ${best}` : ''),
      el('label', 'seed', 'SEED', input),
      this.settingsForm(),
      el(
        'div',
        'help',
        el('p', 'keys', 'ARROWS / WASD fly   SPACE fire   P pause   F fullscreen'),
        el('p', 'fingers', 'LEFT THUMB fly   RIGHT THUMB fire'),
      ),
    );
    this.show('title');
  }

  private buildPause(): void {
    this.panels.pause.replaceChildren(
      el('h2', '', 'PAUSED'),
      button('main', () => this.actions.resume(), 'RESUME'),
      this.settingsForm(),
      button('', () => this.actions.fullscreen(), 'FULLSCREEN'),
      button('', () => this.actions.quit(), 'ABANDON RUN'),
    );
  }

  showPause(): void {
    // Rebuilt so that it shows settings changed on the title screen.
    this.buildPause();
    this.show('pause');
  }

  private settingsForm(): HTMLElement {
    const slider = (label: string, key: 'music' | 'sfx' | 'shake'): HTMLElement => {
      const input = el('input');
      input.type = 'range';
      input.min = '0';
      input.max = '1';
      input.step = '0.1';
      input.value = String(this.settings[key]);
      input.addEventListener('input', () => this.change({ [key]: Number(input.value) }));
      return el('label', '', label, input);
    };
    const auto = el('input');
    auto.type = 'checkbox';
    auto.checked = this.settings.autoFire;
    auto.addEventListener('change', () => this.change({ autoFire: auto.checked }));
    return el(
      'div',
      'settings',
      slider('MUSIC', 'music'),
      slider('EFFECTS', 'sfx'),
      slider('SHAKE', 'shake'),
      el('label', 'auto', 'TOUCH AUTO-FIRE', auto),
    );
  }

  private change(part: Partial<Settings>): void {
    this.settings = { ...this.settings, ...part };
    this.actions.settings(this.settings);
  }

  showShop(game: Game): void {
    const afford = (price: number): boolean => price <= game.data;
    const cards = game.offers.map((offer, i) => {
      const card = button(
        `card ${offer.tier}`,
        () => this.shopReady() && this.actions.buy(i),
        el('span', 'tier', `${i + 1}  ${offer.tier.toUpperCase()}`),
        el('strong', '', offer.name),
        el('span', 'gain', offer.gain),
        el('span', 'loss', offer.loss ?? 'no side effects'),
        el('span', 'price', offer.price === 0 ? 'FREE' : `${offer.price} DATA`),
      );
      card.disabled = !afford(offer.price);
      return card;
    });
    const price = rerollPrice(game.level, game.rerolls);
    const reroll = button(
      '',
      () => this.shopReady() && this.actions.reroll(),
      `R  REROLL  ${price}`,
    );
    reroll.disabled = !afford(price);
    this.panels.shop.replaceChildren(
      el(
        'header',
        '',
        el('h2', '', 'PICK ONE AND JUMP'),
        el('p', '', `${Math.floor(game.data)} DATA   HULL ${Math.ceil(game.player.health)}`),
      ),
      el('div', 'cards', ...cards),
      el(
        'footer',
        '',
        reroll,
        button('', () => this.shopReady() && this.actions.skip(), '4  KEEP DATA, JUMP'),
      ),
    );
    if (this.screen !== 'shop') this.shopSince = performance.now();
    this.show('shop');
  }

  shopReady(): boolean {
    return performance.now() - this.shopSince > 350;
  }

  showEnd(game: Game, best: number, record: boolean): void {
    const won = game.phase === 'won';
    this.panels.end.classList.toggle('won', won);
    this.panels.end.replaceChildren(
      el('h2', '', won ? 'SYSTEM RESTORED' : 'KERNEL PANIC'),
      el('p', 'final', String(game.score)),
      el('p', 'best', record ? 'NEW BEST' : `BEST ${best}`),
      el(
        'p',
        '',
        `LEVEL ${game.level}   KILLS ${game.kills}   TIME ${clock(game.time)}   SEED ${game.seed}`,
      ),
      button('main', () => this.actions.retry(false), 'RUN AGAIN'),
      button('', () => this.actions.retry(true), 'SAME SEED'),
      button('', () => this.actions.quit(), 'TITLE'),
    );
    this.show('end');
  }
}

const clock = (seconds: number): string =>
  `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`;

/** The splash of the original game, redrawn: skull, traces, cyan to green. */
function logo(): HTMLCanvasElement {
  const canvas = el('canvas', 'logo');
  canvas.width = 1120;
  canvas.height = 420;
  canvas.setAttribute('role', 'img');
  canvas.setAttribute('aria-label', 'Kernel Panic');
  const ctx = canvas.getContext('2d')!;
  const g = ctx.createLinearGradient(180, 0, 940, 0);
  g.addColorStop(0, '#35e4ff');
  g.addColorStop(1, '#b8ff5c');
  ctx.strokeStyle = g;
  ctx.fillStyle = g;
  ctx.lineWidth = 5;
  ctx.shadowColor = '#35e4ff';
  ctx.shadowBlur = 22;
  for (const side of [-1, 1]) {
    for (let i = 0; i < 4; i++) {
      const x = 560 + side * 84;
      const y = 40 + i * 34;
      const bend = 560 + side * (150 + i * 26);
      const end = 560 + side * (400 - i * 45);
      const drop = (i - 1.5) * 14;
      ctx.beginPath();
      ctx.moveTo(x, y);
      ctx.lineTo(bend, y);
      ctx.lineTo(bend + side * Math.abs(drop), y + drop);
      ctx.lineTo(end, y + drop);
      ctx.stroke();
      ctx.beginPath();
      ctx.arc(end, y + drop, 8, 0, Math.PI * 2);
      ctx.fill();
    }
  }
  pixelArt(ctx, SKULL, 560 - 5.5 * 16, 10, 16);
  const px = 14;
  pixelText(ctx, 'KERNEL PANIC', 560 - textWidth('KERNEL PANIC', px) / 2, 250, px);
  return canvas;
}
