import { createHash } from 'node:crypto';
import { existsSync, readFileSync } from 'node:fs';
import { expect, it } from 'vitest';
import { audioFiles } from '../scripts/audio-plugin.js';

const ROOT = new URL('../../', import.meta.url);

it('keeps every original audio file byte for byte', () => {
  const lines = readFileSync(new URL('../audio.sha256', import.meta.url), 'utf8')
    .trim()
    .split('\n');
  expect(lines.length).toBeGreaterThan(80);
  for (const line of lines) {
    const [hash, path] = [line.slice(0, 64), line.slice(66)];
    const url = new URL(path.split('/').map(encodeURIComponent).join('/'), ROOT);
    expect(createHash('sha256').update(readFileSync(url)).digest('hex'), path).toBe(hash);
  }
});

it('serves all sixteen music tracks and the three voices from the originals', () => {
  const files = [...audioFiles()];
  expect(files.filter(([name]) => name.startsWith('audio/music/'))).toHaveLength(16);
  expect(files.filter(([name]) => name.startsWith('audio/voice/'))).toHaveLength(3);
  expect(files.every(([, path]) => existsSync(path))).toBe(true);
});
