import { defineConfig } from 'vitest/config';
import { originalAudio } from './scripts/audio-plugin.js';

export default defineConfig({
  // Relative URLs let the same build run on itch.io, on any sub-path and inside Electron.
  base: './',
  plugins: [originalAudio()],
  worker: { format: 'es' },
  build: { target: 'es2022', assetsInlineLimit: 0 },
  // Whole maps and runs are computed here: the default 5 s is too tight on a busy machine.
  test: { include: ['tests/**/*.test.ts'], testTimeout: 30_000 },
});
