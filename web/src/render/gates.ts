import type { Ctx } from './pixels';

export const GATES = ['AND', 'OR', 'NOT', 'NAND', 'NOR', 'XOR', 'XNOR'] as const;
export type GateKind = (typeof GATES)[number];

type Bits = readonly boolean[];

interface GateDef {
  output: (...bits: boolean[]) => boolean;
  /** Input signals shown while the gate is closed and open. */
  off: Bits;
  on: Bits;
  body: 'and' | 'or' | 'triangle';
  /** The small circle that means "inverted". */
  bubble: boolean;
  /** The second curve of exclusive gates. */
  double: boolean;
}

// prettier-ignore
const DEFS: Record<GateKind, GateDef> = {
  AND:  { output: (a, b) => a! && b!,    off: [true, false],  on: [true, true],   body: 'and',      bubble: false, double: false },
  OR:   { output: (a, b) => a! || b!,    off: [false, false], on: [false, true],  body: 'or',       bubble: false, double: false },
  NOT:  { output: (a) => !a,             off: [true],         on: [false],        body: 'triangle', bubble: true,  double: false },
  NAND: { output: (a, b) => !(a && b),   off: [true, true],   on: [true, false],  body: 'and',      bubble: true,  double: false },
  NOR:  { output: (a, b) => !(a || b),   off: [true, false],  on: [false, false], body: 'or',       bubble: true,  double: false },
  XOR:  { output: (a, b) => a !== b,     off: [true, true],   on: [true, false],  body: 'or',       bubble: false, double: true },
  XNOR: { output: (a, b) => a === b,     off: [false, true],  on: [true, true],   body: 'or',       bubble: true,  double: true },
};

export const gateDef = (kind: GateKind): GateDef => DEFS[kind];

/** Traces the standard symbol, about 60 units wide, centred on the origin. */
export function traceGate(ctx: Ctx, kind: GateKind): void {
  const { body, bubble, double, on } = DEFS[kind];
  const pins = on.length === 1 ? [0] : [-8, 8];
  const back = body === 'or' ? -11 : -15;
  const nose = bubble ? 25 : 17;
  ctx.beginPath();
  for (const y of pins) {
    ctx.moveTo(-29, y);
    ctx.lineTo(double ? back - 6 : back, y);
  }
  ctx.moveTo(nose, 0);
  ctx.lineTo(31, 0);
  if (double) {
    ctx.moveTo(-22, -17);
    ctx.quadraticCurveTo(-11, 0, -22, 17);
  }
  if (bubble) {
    ctx.moveTo(25, 0);
    ctx.arc(21, 0, 4, 0, Math.PI * 2);
  }
  ctx.moveTo(-15, -17);
  if (body === 'and') {
    ctx.lineTo(0, -17);
    ctx.arc(0, 0, 17, -Math.PI / 2, Math.PI / 2);
    ctx.lineTo(-15, 17);
  } else if (body === 'or') {
    ctx.quadraticCurveTo(8, -17, 17, 0);
    ctx.quadraticCurveTo(8, 17, -15, 17);
    ctx.quadraticCurveTo(-4, 0, -15, -17);
  } else {
    ctx.lineTo(17, 0);
    ctx.lineTo(-15, 17);
  }
  ctx.closePath();
}
