# Kernel Panic

A fast arcade shooter set inside a failing computer. Every level is a generated map: destroy the
threats, open the logic gate, then leave safely or stay for a bigger reward.

It runs in desktop and mobile browsers and is packaged for Linux and Windows. It is written in
TypeScript and Canvas 2D with no runtime dependencies, and every picture is drawn by code.

Play it on [itch.io](https://coulisse.itch.io/kernel-panic).

## Run it

Node.js 24 is required.

```bash
git clone https://github.com/coulisse/kernel_panic.git
cd kernel_panic/web
npm ci
npm run dev
```

[`web/README.md`](web/README.md) covers the controls, structure, tests, packages and releases.

## Layout

| Path                                 | Content                                              |
| ------------------------------------ | ---------------------------------------------------- |
| `web/`                               | The game, its tests and the desktop wrapper          |
| `assets/music/`, `assets/sound/`     | Original audio, read by the build and never modified |
| `.github/workflows/web.yml`          | Checks on every change                               |
| `.github/workflows/web-release.yml`  | Publishes to itch.io and GitHub from `web-v*` tags   |
| [`web/CHANGELOG.md`](web/CHANGELOG.md) | Changes by version                                 |
| [`CREDITS.md`](CREDITS.md)           | Audio credits                                        |

## The Godot version

The game began as a Godot 4.5 project, now retired. Its last version is at the tag
`build-e88f15d35ea54974ef6190297222f4baf04f3d3c`.

## License

MIT, see [`LICENSE.txt`](LICENSE.txt). The audio belongs to its authors.
