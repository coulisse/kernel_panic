/** 5x7 bitmap font, one byte per row: the same letters mark the logo, banners and chips. */
const FONT: Record<string, string> = {
  A: '0e11111f111111',
  B: '1e11111e11111e',
  C: '0e11101010110e',
  D: '1e11111111111e',
  E: '1f10101e10101f',
  F: '1f10101e101010',
  G: '0e11101711110f',
  H: '1111111f111111',
  I: '0e04040404040e',
  J: '0702020202120c',
  K: '11121418141211',
  L: '1010101010101f',
  M: '111b1515111111',
  N: '11111915131111',
  O: '0e11111111110e',
  P: '1e11111e101010',
  Q: '0e11111115120d',
  R: '1e11111e141211',
  S: '0f10100e01011e',
  T: '1f040404040404',
  U: '1111111111110e',
  V: '11111111110a04',
  W: '1111111515150a',
  X: '11110a040a1111',
  Y: '1111110a040404',
  Z: '1f01020408101f',
  '0': '0e11131519110e',
  '1': '040c040404040e',
  '2': '0e11010204081f',
  '3': '1f02040201110e',
  '4': '02060a121f0202',
  '5': '1f101e0101110e',
  '6': '0608101e11110e',
  '7': '1f010204080808',
  '8': '0e11110e11110e',
  '9': '0e11110f01020c',
  _: '0000000000001f',
  '-': '0000001f000000',
  '+': '0004041f040400',
  '.': '00000000000c0c',
  ':': '000c0c000c0c00',
  '!': '04040404040004',
  '/': '01010204081010',
};

export const SKULL = [
  '.....#.....',
  '....###....',
  '..#######..',
  '.#########.',
  '.##..#..##.',
  '.##..#..##.',
  '.####.####.',
  '..#######..',
  '..##.#.##..',
  '..#..#..#..',
];

/** Any 2D context: on screen or off. */
export type Ctx = CanvasRenderingContext2D | OffscreenCanvasRenderingContext2D;

export const textWidth = (text: string, px: number): number => (text.length * 6 - 1) * px;

/** Draws text from its top-left corner; `px` is the side of one font pixel. */
export function pixelText(ctx: Ctx, text: string, x: number, y: number, px: number): void {
  ctx.beginPath();
  for (let i = 0; i < text.length; i++) {
    const rows = FONT[text[i]!.toUpperCase()];
    if (!rows) continue;
    for (let r = 0; r < 7; r++) {
      const bits = parseInt(rows.slice(r * 2, r * 2 + 2), 16);
      for (let c = 0; c < 5; c++) {
        // Long runs become one rectangle, which avoids seams at fractional sizes.
        let run = 0;
        while (c + run < 5 && bits & (16 >> (c + run))) run++;
        if (run === 0) continue;
        ctx.rect(x + (i * 6 + c) * px, y + r * px, run * px, px);
        c += run;
      }
    }
  }
  ctx.fill();
}

export function pixelArt(ctx: Ctx, rows: string[], x: number, y: number, px: number): void {
  ctx.beginPath();
  rows.forEach((row, r) => {
    for (const match of row.matchAll(/#+/g)) {
      ctx.rect(x + match.index * px, y + r * px, match[0].length * px, px);
    }
  });
  ctx.fill();
}
