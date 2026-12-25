# Kernel Panic: web and desktop game

The game, in strict TypeScript and Canvas 2D, with no runtime dependencies.
One build runs in desktop browsers, mobile browsers and inside Electron (Linux, Windows).

## Run and check

Node.js 24 is required. All commands run from `web/`.

| Command                                | What it does                                               |
| -------------------------------------- | ---------------------------------------------------------- |
| `npm ci`                               | Installs the development tools                             |
| `npm run dev`                          | Development server (add `-- --host` to open it on a phone) |
| `npm run build` then `npm run preview` | Production build in `dist/`, served locally                |
| `npm run check`                        | Types, lint, unit tests, build, browser tests              |
| `npm run desktop`                      | Builds and opens the desktop window                        |
| `npm run package:linux`                | `release/Kernel Panic-<version>.AppImage`                  |
| `npm run package:windows`              | `release/Kernel Panic-<version>-win.zip`                   |

`npx playwright install chromium` is needed once before the browser tests.

On distributions that restrict user namespaces (Ubuntu 24.04 and later) Electron refuses to start
from `node_modules`; use `npm run desktop -- --no-sandbox`. To check a package without playing it:

```bash
xvfb-run -a "./release/Kernel Panic-1.1.0.AppImage" --appimage-extract-and-run --smoke-test
```

The full map check builds and validates 1,000 maps of each kind (about three minutes):

```bash
WORLD_SEEDS=1000 npx vitest run tests/world-bulk.test.ts --disable-console-intercept
```

## Release

Set the version in `package.json` and `CHANGELOG.md`, commit, then push a matching tag:

```bash
git tag web-v1.1.0 && git push origin web-v1.1.0
```

`.github/workflows/web-release.yml` repeats every check, starts the Linux package and then publishes
to the `html`, `linux` and `windows` channels of itch.io and as a GitHub release.

## Play

| Action      | Keyboard             | Touch                                          |
| ----------- | -------------------- | ---------------------------------------------- |
| Turn, fly   | Arrows or WASD       | Left thumb: small push turns, full push flies  |
| Fire        | Space, Ctrl or mouse | Right thumb; automatic near enemies by default |
| Pause       | P or Esc             | Pause button                                   |
| Fullscreen  | F                    | Pause menu                                     |
| Shop choice | 1, 2, 3              | Tap a card                                     |
| Reroll/skip | R / 4 or Enter       | Buttons                                        |

Destroy 75% of a level's threat to open the gate. Leaving is safe; staying raises the bonus on data
and score every 10 seconds, up to x3, while waves grow and, after 30 seconds, every enemy speeds up.
Kills in a row raise the multiplier up to x8, a hit halves it, near misses keep it alive.

The seed on the title screen, or `?seed=anything` in the address, reproduces a run's maps.

## Structure

| Folder          | Content                                                                |
| --------------- | ---------------------------------------------------------------------- |
| `src/core`      | Math, seeded random numbers, fixed 60 Hz step                          |
| `src/sim`       | All the rules. No DOM, clock or unseeded randomness (lint enforces it) |
| `src/sim/world` | Map pipeline: shape, connect, place, validate, retry                   |
| `src/render`    | Drawing only; every picture is made by code                            |
| `src/audio`     | Synthesized effects, original music and voices                         |
| `src/input`     | Keyboard and touch, merged into one `Input`                            |
| `src/ui`        | HUD and screens (HTML), stored settings                                |
| `src/app.ts`    | Joins the parts: clock, screens, event delivery                        |
| `electron`      | Desktop window and its file server                                     |

The simulation never calls the outside. Each `Game.step(input)` leaves a list of events
(`src/sim/events.ts`), which drawing and audio read. The same seed and inputs always give the same
run, so rules are tested headless, including whole runs played by a bot (`tests/bot.ts`).

Where to change things:

- **Balance**: `src/sim/difficulty.ts` (curve), `src/sim/entities.ts` (enemies), `src/sim/stats.ts` (ship)
- **Shop offers**: `OFFERS` in `src/sim/shop.ts`
- **New map kind**: `WORLD_KINDS` in `types.ts`, a shape in `shapes.ts`
- **New theme**: `THEMES` in `src/render/themes.ts` (palette, wall pattern, edge), a background in
  `backdrop.ts`. Themes and map kinds combine freely
- **New gate**: `src/render/gates.ts`
- **New enemy**: `ENEMIES` in `entities.ts`, behaviour in `enemies.ts`, outline in `sprites.ts`

Colour has a meaning: red and orange hurt, cyan is the player, yellow is loot, lime is the exit. Theme
palettes stay cool so that threats are always readable.

## Audio

Music and voices are the files in `../assets`, never copied into this folder nor modified: the build
plugin serves them, and `audio.sha256` lets a test detect any change. Browsers without OGG support
play the three MP3 tracks. Credits are in `../CREDITS.md`.
