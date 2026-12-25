import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { parseRange, resolveFile, serveFile } from '../electron/files.js';

let root: string;
beforeAll(() => {
  root = mkdtempSync(join(tmpdir(), 'kernel-panic-'));
  writeFileSync(join(root, 'index.html'), '<p>ok</p>');
  writeFileSync(join(root, 'Search & #1!.ogg'), '0123456789');
});
afterAll(() => rmSync(root, { recursive: true }));

const get = (path: string, headers: Record<string, string> = {}): Promise<Response> =>
  serveFile(root, new Request(`http://game${path}`, { headers }));

describe('desktop file server', () => {
  it('serves the page and files with unusual names', async () => {
    expect(await (await get('/')).text()).toBe('<p>ok</p>');
    const track = await get(`/${encodeURIComponent('Search & #1!.ogg')}`);
    expect(track.headers.get('content-type')).toBe('audio/ogg');
    expect(await track.text()).toBe('0123456789');
  });

  it('never leaves its folder', async () => {
    expect(resolveFile('/srv/dist', 'app://game/..%2f..%2fetc%2fpasswd')).toBeNull();
    expect(resolveFile('/srv/dist', 'app://game/..%2fdist-other%2fx')).toBeNull();
    expect(resolveFile('/srv/dist', 'app://game/%E0%A4%A')).toBeNull();
    expect((await get('/missing.js')).status).toBe(404);
  });

  it('answers byte ranges', async () => {
    const part = await get(`/${encodeURIComponent('Search & #1!.ogg')}`, { range: 'bytes=2-4' });
    expect(part.status).toBe(206);
    expect(part.headers.get('content-range')).toBe('bytes 2-4/10');
    expect(await part.text()).toBe('234');
    expect(parseRange('bytes=5-', 10)).toEqual({ start: 5, end: 9 });
    expect(parseRange('bytes=-3', 10)).toEqual({ start: 7, end: 9 });
    expect(parseRange('bytes=20-', 10)).toBeNull();
    expect(parseRange(null, 10)).toBeNull();
  });
});
