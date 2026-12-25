import { App } from './app';
import './ui/style.css';

const query = new URLSearchParams(location.search);
const app = new App(
  document.querySelector<HTMLCanvasElement>('#game')!,
  document.querySelector<HTMLElement>('#ui')!,
  query.get('seed') ?? '',
);

// Lets browser tests read the state; never present for normal players.
if (import.meta.env.DEV || query.has('debug')) Object.assign(window, { __kp: app });
