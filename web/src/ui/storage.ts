export interface Settings {
  music: number;
  sfx: number;
  /** 0..1, screen shake and glitch strength. */
  shake: number;
  autoFire: boolean;
}

export const DEFAULTS: Settings = { music: 0.6, sfx: 0.7, shake: 1, autoFire: true };

const SETTINGS = 'kernel-panic.settings';
const BEST = 'kernel-panic.best';

const volume = (v: unknown, fallback: number): number =>
  typeof v === 'number' && v >= 0 && v <= 1 ? v : fallback;

/** Accepts anything a browser may have stored, including nothing and leftovers. */
export function parseSettings(text: string | null, defaults = DEFAULTS): Settings {
  let raw: Partial<Record<keyof Settings, unknown>> = {};
  try {
    const value: unknown = JSON.parse(text ?? '{}');
    if (value && typeof value === 'object') raw = value;
  } catch {
    // Unreadable settings are replaced by the defaults.
  }
  return {
    music: volume(raw.music, defaults.music),
    sfx: volume(raw.sfx, defaults.sfx),
    shake: volume(raw.shake, defaults.shake),
    autoFire: typeof raw.autoFire === 'boolean' ? raw.autoFire : defaults.autoFire,
  };
}

/** Storage can be blocked, for example inside a third-party frame: the game must still run. */
function safely<T>(action: () => T, fallback: T): T {
  try {
    return action();
  } catch {
    return fallback;
  }
}

export const loadSettings = (defaults = DEFAULTS): Settings =>
  parseSettings(
    safely(() => localStorage.getItem(SETTINGS), null),
    defaults,
  );

export const saveSettings = (settings: Settings): void =>
  safely(() => localStorage.setItem(SETTINGS, JSON.stringify(settings)), undefined);

export const loadBest = (): number =>
  safely(() => Math.max(0, Number(localStorage.getItem(BEST)) || 0), 0);

export const saveBest = (score: number): void =>
  safely(() => localStorage.setItem(BEST, String(score)), undefined);
