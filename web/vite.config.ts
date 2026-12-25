import { defineConfig } from 'vitest/config';
import { originalAudio } from './scripts/audio-plugin.js';

export default defineConfig({
  // Relative URLs let the same build run on itch.io, on any sub-path and inside Electron.
  base: './',
  plugins: [originalAudio()],
  worker: { format: 'es' },
  build: { target: 'es2022', assetsInlineLimit: 0 },
  test: { include: ['tests/**/*.test.ts'] },
});
