export const TICK_RATE = 60;
export const DT = 1 / TICK_RATE;

/** Turns irregular frame times into whole simulation ticks. */
export class FixedStep {
  private accumulator = 0;

  constructor(private readonly maxTicks = 5) {}

  /** Returns how many ticks to run now; `alpha` is then the fraction of the next one. */
  advance(seconds: number): number {
    this.accumulator += Math.max(0, seconds);
    const ticks = Math.floor(this.accumulator / DT + 1e-6);
    this.accumulator = Math.max(0, this.accumulator - ticks * DT);
    // After a stall the lost time is dropped: catching up would only cause another stall.
    return Math.min(ticks, this.maxTicks);
  }

  get alpha(): number {
    return Math.min(1, this.accumulator / DT);
  }

  reset(): void {
    this.accumulator = 0;
  }
}
