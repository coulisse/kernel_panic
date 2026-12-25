import { generateWorld } from './generate';
import type { WorldSpec } from './types';

self.onmessage = (event: MessageEvent<{ id: number; spec: WorldSpec }>): void => {
  const world = generateWorld(event.data.spec);
  self.postMessage({ id: event.data.id, world }, { transfer: [world.dist.buffer] });
};
