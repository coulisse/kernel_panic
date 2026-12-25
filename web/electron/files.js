import { readFile } from 'node:fs/promises';
import { extname, resolve, sep } from 'node:path';

const TYPES = {
  '.html': 'text/html',
  '.js': 'text/javascript',
  '.css': 'text/css',
  '.ogg': 'audio/ogg',
  '.mp3': 'audio/mpeg',
  '.wav': 'audio/wav',
};

/** Path inside `root` for a URL, or null when it points anywhere else. */
export function resolveFile(root, url) {
  let name;
  try {
    name = decodeURIComponent(new URL(url).pathname);
  } catch {
    return null;
  }
  if (name.includes('\0')) return null;
  const path = resolve(root, `.${name === '/' ? '/index.html' : name}`);
  return path.startsWith(resolve(root) + sep) ? path : null;
}

/** Parses a single `bytes=a-b` range; null means "send everything". */
export function parseRange(header, size) {
  const match = /^bytes=(\d*)-(\d*)$/.exec(header ?? '');
  if (!match || (match[1] === '' && match[2] === '')) return null;
  const start = match[1] === '' ? Math.max(0, size - Number(match[2])) : Number(match[1]);
  const end = match[1] === '' || match[2] === '' ? size - 1 : Math.min(Number(match[2]), size - 1);
  return start <= end ? { start, end } : null;
}

/** Answers a request for a built file. The media element needs ranges to loop and seek. */
export async function serveFile(root, request) {
  const path = resolveFile(root, request.url);
  const data = path && (await readFile(path).catch(() => null));
  if (!data) return new Response('Not found', { status: 404 });
  const headers = {
    'Content-Type': TYPES[extname(path)] ?? 'application/octet-stream',
    'Accept-Ranges': 'bytes',
    'Content-Security-Policy':
      "default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:",
  };
  const range = parseRange(request.headers.get('range'), data.length);
  if (!range) return new Response(data, { headers });
  headers['Content-Range'] = `bytes ${range.start}-${range.end}/${data.length}`;
  return new Response(data.subarray(range.start, range.end + 1), { status: 206, headers });
}
