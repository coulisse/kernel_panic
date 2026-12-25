import { mixSeed, Rng } from '../core/rng';
import type { GateKind } from './gates';
import { GATES } from './gates';
import type { ThemeName } from './themes';
import { THEME_NAMES } from './themes';

export interface Look {
  theme: ThemeName;
  gate: GateKind;
}

/** Deals shuffled full decks, so everything is seen once before anything returns. */
function deal<T>(items: readonly T[], seed: number, salt: number, index: number): T {
  let cards: T[] = [];
  for (let round = 0; round <= Math.floor(index / items.length); round++) {
    const last = cards.at(-1);
    cards = new Rng(mixSeed(seed, salt, round)).shuffle([...items]);
    // The last card of a deck must not open the next one.
    if (cards[0] === last) cards.push(cards.shift()!);
  }
  return cards[index % items.length]!;
}

/** Theme and exit of a level. Independent of the map shape, so the two combine freely. */
export const levelLook = (runSeed: number, level: number): Look => ({
  theme: deal(THEME_NAMES, runSeed, 0x7e3e, level - 1),
  gate: deal(GATES, runSeed, 0x6a7e, level - 1),
});
