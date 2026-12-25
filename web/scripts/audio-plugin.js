import { createReadStream, readdirSync, readFileSync, statSync } from 'node:fs';
import { extname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ASSETS = fileURLToPath(new URL('../../assets/', import.meta.url));
const VOICES = ['Go Go Go!.wav', 'Good Job 1.wav', 'You NOOB!.wav'];
const MIME = { '.ogg': 'audio/ogg', '.mp3': 'audio/mpeg', '.wav': 'audio/wav' };

/** Served name -> original file. The originals in `assets/` stay the only copy in git. */
export function audioFiles() {
  const files = new Map();
  for (const name of readdirSync(join(ASSETS, 'music')).sort()) {
    if (extname(name) in MIME) files.set(`audio/music/${name}`, join(ASSETS, 'music', name));
  }
  for (const name of VOICES) files.set(`audio/voice/${name}`, join(ASSETS, 'sound', name));
  return files;
}

/** Vite plugin: serves the original audio in development and copies it, byte for byte, on build. */
export function originalAudio() {
  const files = audioFiles();
  return {
    name: 'original-audio',
    configureServer(server) {
      server.middlewares.use((req, res, next) => {
        const name = decodeURIComponent((req.url ?? '').split('?')[0].slice(1));
        const path = files.get(name);
        if (!path) return next();
        res.setHeader('Content-Type', MIME[extname(path)]);
        res.setHeader('Content-Length', statSync(path).size);
        createReadStream(path).pipe(res);
      });
    },
    generateBundle() {
      for (const [fileName, path] of files) {
        this.emitFile({ type: 'asset', fileName, source: readFileSync(path) });
      }
    },
  };
}
