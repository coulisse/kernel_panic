import type { StickView } from '../render/renderer';
import type { Input } from '../sim/game';

const STICK_RADIUS = 56;
const DEAD_ZONE = 0.18;
/** Below this the stick only turns the ship; beyond it the engine runs as well. */
const THRUST_ZONE = 0.5;

const LEFT = ['ArrowLeft', 'KeyA'];
const RIGHT = ['ArrowRight', 'KeyD'];
const UP = ['ArrowUp', 'KeyW'];
const DOWN = ['ArrowDown', 'KeyS'];
const FIRE = ['Space', 'ControlLeft', 'ControlRight'];
const GAME_KEYS = new Set([...LEFT, ...RIGHT, ...UP, ...DOWN, ...FIRE]);

/** What a stick position asks for. Offsets are in units of the stick radius. */
export function stickInput(dx: number, dy: number): Pick<Input, 'heading' | 'thrust'> {
  const reach = Math.hypot(dx, dy);
  if (reach < DEAD_ZONE) return { heading: null, thrust: false };
  return { heading: Math.atan2(dy, dx), thrust: reach >= THRUST_ZONE };
}

/** Keyboard and touch, merged into the one shape the simulation understands. */
export class Controls {
  touch = false;
  /** Called the first time a finger is used, to switch the interface over. */
  onTouch: () => void = () => {};
  private readonly keys = new Set<string>();
  private stickId = -1;
  private stick: StickView | null = null;
  private readonly fireIds = new Set<number>();

  constructor(private readonly surface: HTMLElement) {
    window.addEventListener('keydown', (e) => {
      if (GAME_KEYS.has(e.code) && !isFormControl(e.target)) e.preventDefault();
      this.keys.add(e.code);
    });
    window.addEventListener('keyup', (e) => this.keys.delete(e.code));
    window.addEventListener('blur', () => this.release());
    surface.addEventListener('pointerdown', (e) => this.down(e));
    surface.addEventListener('pointermove', (e) => this.move(e));
    for (const type of ['pointerup', 'pointercancel', 'lostpointercapture'] as const) {
      surface.addEventListener(type, (e) => this.up(e));
    }
    surface.addEventListener('contextmenu', (e) => e.preventDefault());
  }

  /** Forgets everything held down: a key released while paused would stay stuck otherwise. */
  release(): void {
    this.keys.clear();
    this.fireIds.clear();
    this.stickId = -1;
    this.stick = null;
  }

  get stickView(): StickView | null {
    return this.stick;
  }

  read(autoFire: boolean): Input {
    const held = (codes: string[]): boolean => codes.some((c) => this.keys.has(c));
    const stick = this.stick
      ? stickInput(this.stick.dx / STICK_RADIUS, this.stick.dy / STICK_RADIUS)
      : { heading: null, thrust: false };
    return {
      turn: Number(held(RIGHT)) - Number(held(LEFT)),
      heading: stick.heading,
      thrust: held(UP) || stick.thrust,
      brake: held(DOWN),
      fire: held(FIRE) || this.fireIds.size > 0 || autoFire,
    };
  }

  private down(e: PointerEvent): void {
    if (e.pointerType === 'mouse') {
      if (e.button === 0) this.fireIds.add(e.pointerId);
      return;
    }
    e.preventDefault();
    if (!this.touch) {
      this.touch = true;
      this.onTouch();
    }
    this.surface.setPointerCapture(e.pointerId);
    if (e.clientX < this.surface.clientWidth / 2 && this.stickId < 0) {
      this.stickId = e.pointerId;
      this.stick = { x: e.clientX, y: e.clientY, dx: 0, dy: 0, radius: STICK_RADIUS };
    } else {
      this.fireIds.add(e.pointerId);
    }
  }

  private move(e: PointerEvent): void {
    const s = this.stick;
    if (!s || e.pointerId !== this.stickId) return;
    s.dx = e.clientX - s.x;
    s.dy = e.clientY - s.y;
    const reach = Math.hypot(s.dx, s.dy);
    if (reach <= STICK_RADIUS) return;
    // The base follows the finger, so reversing direction never needs a long swipe back.
    const extra = 1 - STICK_RADIUS / reach;
    s.x += s.dx * extra;
    s.y += s.dy * extra;
    s.dx -= s.dx * extra;
    s.dy -= s.dy * extra;
  }

  private up(e: PointerEvent): void {
    this.fireIds.delete(e.pointerId);
    if (e.pointerId !== this.stickId) return;
    this.stickId = -1;
    this.stick = null;
  }
}

const isFormControl = (target: EventTarget | null): boolean =>
  target instanceof HTMLInputElement || target instanceof HTMLButtonElement;
