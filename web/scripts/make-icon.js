// Draws the application icon from the pixel skull used in the game, without any image library.
import { writeFileSync } from 'node:fs';
import { crc32, deflateSync } from 'node:zlib';
import { SKULL } from '../src/render/pixels.ts';

const SIZE = 512;
const PIXEL = 36;
const left = (SIZE - SKULL[0].length * PIXEL) / 2;
const top = (SIZE - SKULL.length * PIXEL) / 2;

const rows = Buffer.alloc(SIZE * (SIZE * 4 + 1));
for (let y = 0; y < SIZE; y++) {
  for (let x = 0; x < SIZE; x++) {
    const lit = SKULL[Math.floor((y - top) / PIXEL)]?.[Math.floor((x - left) / PIXEL)] === '#';
    const border = Math.min(x, y, SIZE - 1 - x, SIZE - 1 - y) < 14;
    const t = x / SIZE;
    const bright = [53 + 131 * t, 228 + 27 * t, 255 - 163 * t];
    const color = lit || border ? bright : [4, 20, 26];
    rows.set([...color.map(Math.round), 255], y * (SIZE * 4 + 1) + 1 + x * 4);
  }
}

function chunk(type, data) {
  const body = Buffer.concat([Buffer.from(type, 'latin1'), data]);
  const out = Buffer.alloc(body.length + 8);
  out.writeUInt32BE(data.length, 0);
  body.copy(out, 4);
  out.writeUInt32BE(crc32(body), body.length + 4);
  return out;
}

const header = Buffer.alloc(13);
header.writeUInt32BE(SIZE, 0);
header.writeUInt32BE(SIZE, 4);
header.set([8, 6, 0, 0, 0], 8);
const png = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  chunk('IHDR', header),
  chunk('IDAT', deflateSync(rows, { level: 9 })),
  chunk('IEND', Buffer.alloc(0)),
]);
writeFileSync(new URL('../electron/icon.png', import.meta.url), png);
