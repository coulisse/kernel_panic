# Changelog

## Unreleased

### Security

- Patched versions of `tar`, `minimatch` and `semver`, used only by the packaging tools, are forced
  through `overrides` until electron-builder adopts them.

### Removed

- The original Godot project. This version is now the official one; the last Godot build stays
  available at the tag `build-e88f15d35ea54974ef6190297222f4baf04f3d3c`.

## 1.1.0

### Added

- Eight visual themes, independent of the map shape: motherboard, source code, hard disk, deep
  network, fragmented heap, silicon crystal, coolant loop and corrupted sector.
- Seven exit gates: AND, OR, NOT, NAND, NOR, XOR and XNOR, with input signals that match their logic.

### Changed

- Gentler difficulty curve: smaller first waves, weaker and slower early enemies, one new enemy kind
  at a time, elites from level 6, more hull restored between levels and cheaper early shops.

## 1.0.0

First version of the TypeScript port.

### Added

- Desktop and mobile browser build, Linux AppImage and Windows zip.
- Map pipeline with reproducible seeds, repaired connections and reachability validation.
- Touch controls: floating stick, fire with the other thumb, optional auto-fire.
- Combo multiplier, near-miss reward, and a growing bonus for staying after the gate opens.
- Enemies with a visible warning before every attack: drone, dart, spammer, forker, spinner, turret.
- One-tap shop with one safe, one risky and one free but dangerous offer.
- Hitstop, screen shake (adjustable), knockback, off-screen threat arrows and radar.

### Changed

- All graphics are drawn by code in a new circuit-board style.
- All sound effects are synthesized. Music and voices are the original files.
- The ship has the original speed, turn rate and drift, with collisions against the exact walls.
