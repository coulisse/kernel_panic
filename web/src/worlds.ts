import { generateWorld } from './sim/world/generate';
import type { World, WorldSpec } from './sim/world/types';
import WorldWorker from './sim/world/worker?worker';

/** Builds maps away from the main thread, ahead of time, so no level change ever stalls. */
export class Worlds {
  private worker: Worker | null = null;
  private readonly waiting = new Map<number, { spec: WorldSpec; done: (w: World) => void }>();
  private readonly ready = new Map<string, Promise<World>>();
  private ids = 0;

  constructor() {
    try {
      this.worker = new WorldWorker();
      this.worker.onmessage = (e: MessageEvent<{ id: number; world: World }>) => {
        this.waiting.get(e.data.id)?.done(e.data.world);
        this.waiting.delete(e.data.id);
      };
      this.worker.onerror = () => this.fallBack();
    } catch {
      this.worker = null;
    }
  }

  /** Starts building a map, or returns the one already being built. */
  get(spec: WorldSpec): Promise<World> {
    const key = JSON.stringify(spec);
    let world = this.ready.get(key);
    if (!world) {
      world = this.build(spec);
      this.ready.set(key, world);
      // Two maps are enough: the current one and the next one.
      if (this.ready.size > 2) this.ready.delete(this.ready.keys().next().value!);
    }
    return world;
  }

  private build(spec: WorldSpec): Promise<World> {
    const { worker } = this;
    if (!worker) return Promise.resolve(generateWorld(spec));
    const id = ++this.ids;
    return new Promise((resolve) => {
      this.waiting.set(id, { spec, done: resolve });
      worker.postMessage({ id, spec });
    });
  }

  /** Without a worker the game still runs, with a short pause between levels. */
  private fallBack(): void {
    this.worker?.terminate();
    this.worker = null;
    for (const { spec, done } of this.waiting.values()) done(generateWorld(spec));
    this.waiting.clear();
  }
}
