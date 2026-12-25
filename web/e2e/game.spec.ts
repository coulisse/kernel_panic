import type { Page } from '@playwright/test';
import { expect, test } from '@playwright/test';
import type { App } from '../src/app';

declare global {
  interface Window {
    __kp: App;
  }
}

let errors: string[];

test.beforeEach(async ({ page }) => {
  errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  page.on('console', (m) => m.type() === 'error' && errors.push(m.text()));
  await page.goto('/?debug&seed=7');
});

test.afterEach(() => expect(errors).toEqual([]));

const phase = (page: Page) => page.evaluate(() => window.__kp.game.phase);

async function start(page: Page): Promise<void> {
  await page.getByRole('button', { name: 'START' }).click();
  await expect.poll(() => phase(page)).toBe('playing');
}

/** Puts the ship on an open gate instead of playing a whole level. */
async function reachGate(page: Page): Promise<void> {
  await page.evaluate(() => {
    const { game } = window.__kp;
    game.gate = { ...game.world!.gate };
    game.player.x = game.gate.x;
    game.player.y = game.gate.y;
    game.data = 500;
  });
  await expect.poll(() => phase(page)).toBe('shop');
  await expect(page.getByRole('heading', { name: 'PICK ONE AND JUMP' })).toBeVisible();
}

test('starts, simulates and draws', async ({ page }, info) => {
  await page.waitForTimeout(600);
  await page.screenshot({ path: info.outputPath('title.png') });
  await start(page);
  const before = await page.evaluate(() => window.__kp.game.time);
  await page.waitForTimeout(2500);
  expect(await page.evaluate(() => window.__kp.game.time)).toBeGreaterThan(before + 1);
  await page.screenshot({ path: info.outputPath('play.png') });
  const colours = await page.evaluate(() => {
    const c = window.__kp.renderer.canvas;
    const { data } = c.getContext('2d')!.getImageData(0, 0, c.width, c.height);
    const seen = new Set<number>();
    for (let i = 0; i < data.length; i += 4 * 97) {
      seen.add((data[i]! << 16) | (data[i + 1]! << 8) | data[i + 2]!);
    }
    return seen.size;
  });
  expect(colours).toBeGreaterThan(20);
});

test('goes through the shop into the next level with one choice', async ({ page }, info) => {
  await start(page);
  await reachGate(page);
  await expect(page.locator('.card')).toHaveCount(3);
  for (const card of await page.locator('.card').all())
    await expect(card).toBeInViewport({ ratio: 1 });
  await page.screenshot({ path: info.outputPath('shop.png') });
  await page.waitForTimeout(400);
  await page.locator('.card').first().click();
  await expect.poll(() => page.evaluate(() => window.__kp.game.level)).toBe(2);
  await expect.poll(() => phase(page)).toBe('playing');
  expect(await page.evaluate(() => window.__kp.game.owned.length)).toBe(1);
});

test('ends a run, keeps the best score and starts again', async ({ page }, info) => {
  await start(page);
  await page.evaluate(() => {
    const { game } = window.__kp;
    game.score = 1234;
    game.player.invulnerable = 0;
    game.hurt(9999, game.player.x + 10, game.player.y);
  });
  await expect(page.getByRole('heading', { name: 'KERNEL PANIC' })).toBeVisible();
  await expect(page.getByText('NEW BEST')).toBeVisible();
  await page.screenshot({ path: info.outputPath('end.png') });
  await page.getByRole('button', { name: 'RUN AGAIN' }).click();
  await expect.poll(() => phase(page)).toBe('playing');
  expect(await page.evaluate(() => window.__kp.game.score)).toBe(0);
  await page.reload();
  await expect(page.getByText('BEST 1234')).toBeVisible();
});

test('plays the original music and voices', async ({ page }) => {
  const played: string[] = [];
  page.on('response', (r) => {
    if (r.url().includes('/audio/')) played.push(`${r.status()} ${decodeURIComponent(r.url())}`);
  });
  await start(page);
  await expect.poll(() => played.some((u) => /20[06] .*Interstellar\.ogg/.test(u))).toBe(true);
  await expect.poll(() => played.some((u) => /20[06] .*Go Go Go!\.wav/.test(u))).toBe(true);
});

test('keyboard flies, fires, pauses and picks in the shop', async ({ page, isMobile }) => {
  test.skip(isMobile, 'keyboard only');
  await start(page);
  const angle = await page.evaluate(() => window.__kp.game.player.angle);
  await page.keyboard.down('ArrowRight');
  await page.keyboard.down('Space');
  await page.waitForTimeout(400);
  expect(await page.evaluate(() => window.__kp.game.player.angle)).toBeGreaterThan(angle + 0.5);
  expect(await page.evaluate(() => window.__kp.game.bullets.length)).toBeGreaterThan(0);
  await page.keyboard.up('ArrowRight');
  await page.keyboard.press('KeyP');
  await expect(page.getByRole('heading', { name: 'PAUSED' })).toBeVisible();
  const frozen = await page.evaluate(() => window.__kp.game.time);
  await page.waitForTimeout(300);
  expect(await page.evaluate(() => window.__kp.game.time)).toBe(frozen);
  await page.keyboard.press('KeyP');
  await reachGate(page);
  // Fire, still held or pressed again, must never buy anything.
  await page.waitForTimeout(400);
  await page.keyboard.press('Space');
  expect(await phase(page)).toBe('shop');
  await page.keyboard.press('Digit3');
  await expect.poll(() => page.evaluate(() => window.__kp.game.level)).toBe(2);
});

test('two thumbs fly and fire at the same time', async ({ page, isMobile }, info) => {
  test.skip(!isMobile, 'touch only');
  await start(page);
  const { width, height } = page.viewportSize()!;
  const touch = await page.context().newCDPSession(page);
  const send = (type: string, touchPoints: { x: number; y: number; id: number }[]) =>
    touch.send('Input.dispatchTouchEvent', { type: type as 'touchStart', touchPoints });
  const left = { x: width * 0.2, y: height * 0.7, id: 1 };
  const right = { x: width * 0.85, y: height * 0.7, id: 2 };
  await send('touchStart', [left, right]);
  await send('touchMove', [{ ...left, y: left.y + 50 }, right]);
  await page.waitForTimeout(1300);
  const state = await page.evaluate(() => {
    const { player } = window.__kp.game;
    return { angle: player.angle, thrust: player.thrust, reload: player.reload };
  });
  await page.screenshot({ path: info.outputPath('touch.png') });
  await send('touchEnd', []);
  expect(Math.sin(state.angle)).toBeGreaterThan(0.95);
  expect(state.thrust).toBeGreaterThan(0.5);
  // Only a shot in the last instants leaves the gun reloading.
  expect(state.reload).toBeGreaterThan(-0.05);
});

test('draws every theme, each different from the others', async ({ page, isMobile }) => {
  test.skip(isMobile, 'same drawing code on every screen');
  await start(page);
  const pictures = await page.evaluate(async () => {
    const { renderer, game } = window.__kp;
    const seen: string[] = [];
    for (let level = 1; level <= 8; level++) {
      renderer.setWorld(game.world!, window.__kp.look(level));
      await new Promise((done) => setTimeout(done, 120));
      const small = document.createElement('canvas');
      small.width = small.height = 8;
      small.getContext('2d')!.drawImage(renderer.canvas, 0, 0, 8, 8);
      seen.push(small.toDataURL());
    }
    return seen;
  });
  expect(new Set(pictures).size).toBe(8);
});
