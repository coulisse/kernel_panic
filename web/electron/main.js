import { fileURLToPath } from 'node:url';
import { app, BrowserWindow, protocol, session } from 'electron';
import { serveFile } from './files.js';

const DIST = fileURLToPath(new URL('../dist/', import.meta.url));

// ES modules and workers do not load from file://, so the build gets an origin of its own.
protocol.registerSchemesAsPrivileged([
  {
    scheme: 'app',
    privileges: { standard: true, secure: true, supportFetchAPI: true, stream: true },
  },
]);

app.on('window-all-closed', () => app.quit());

// Not a top-level await: Electron becomes ready only after this module has finished loading.
void app.whenReady().then(openGame);

async function openGame() {
  protocol.handle('app', (request) => serveFile(DIST, request));
  session.defaultSession.setPermissionRequestHandler((_contents, permission, allow) =>
    allow(permission === 'fullscreen'),
  );

  const smoke = process.argv.includes('--smoke-test');
  const window = new BrowserWindow({
    width: 1280,
    height: 720,
    minWidth: 480,
    minHeight: 320,
    backgroundColor: '#02080a',
    autoHideMenuBar: true,
  });
  window.removeMenu();
  // The game never opens other pages.
  window.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
  window.webContents.on('will-navigate', (event) => event.preventDefault());

  await window.loadURL(smoke ? 'app://game/?debug&seed=7' : 'app://game/');
  if (smoke) await runSmokeTest(window);
}

/** Starts a run in the packaged app and reports whether it plays: used to check a package. */
async function runSmokeTest(window) {
  const result = await window.webContents.executeJavaScript(
    `new Promise((resolve) => {
      document.querySelector('button.main').click();
      setTimeout(() => {
        const { game, audio } = window.__kp;
        resolve({ phase: game.phase, time: game.time, music: audio.element.currentTime });
      }, 4000);
    })`,
    true,
  );
  const ok = result.phase === 'playing' && result.time > 1 && result.music > 0.5;
  console.log(`smoke test ${ok ? 'passed' : 'FAILED'}: ${JSON.stringify(result)}`);
  app.exit(ok ? 0 : 1);
}
