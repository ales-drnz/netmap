// The web UI: static files, revalidated by the browser and sent compressed.
//
// Flutter's file names carry no content hash, and the files belong together (the
// icon font holds only the icons of its own release): every one of them is
// `no-cache`, so the browser keeps it but asks each time, and gets a 304 until a
// new release changes it.
//
// The build puts `<file>.br` and `<file>.gz` next to what shrinks (see
// scripts/build-server.mjs). Without them, as in development, the plain file
// is served.

import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

const MIME: Record<string, string> = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
  '.webmanifest': 'application/manifest+json',
  '.txt': 'text/plain; charset=utf-8',
  // Flutter web: the Wasm build must be application/wasm to compile while it
  // downloads; every type missing here (shaders, asset manifests) is plain bytes
  '.wasm': 'application/wasm',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
};

/**
 * Cross-origin isolation, so the Wasm renderer can use threads. Harmless here:
 * the page loads nothing from other origins.
 */
const ISOLATION_HEADERS = {
  'Cross-Origin-Opener-Policy': 'same-origin',
  'Cross-Origin-Embedder-Policy': 'require-corp',
};

/** content codings and their file suffix, best first */
const ENCODINGS = [
  ['br', '.br'],
  ['gzip', '.gz'],
] as const;

const statOf = (p: string): fs.Stats | null => {
  try {
    return fs.statSync(p);
  } catch {
    return null;
  }
};
const isFile = (p: string): boolean => statOf(p)?.isFile() ?? false;

/**
 * `rest` is the request path without the leading `/`, still encoded.
 * Returns the file to serve, 'fallback' for the SPA, or null when the request
 * tries to leave the folder (or does not decode).
 */
export function resolveStatic(webDir: string, rest: string): string | 'fallback' | null {
  let decoded: string;
  try {
    decoded = decodeURIComponent(rest.split('?')[0] as string);
  } catch {
    return null;
  }
  if (decoded.includes('\0') || decoded.includes('\\')) return null;
  const segs = decoded.split('/').filter((s) => s !== '' && s !== '.');
  if (segs.some((s) => s === '..')) return null;
  if (!segs.length) return 'fallback';
  const root = path.resolve(webDir);
  const full = path.resolve(root, ...segs);
  if (!full.startsWith(root + path.sep)) return null;
  if (!isFile(full)) return 'fallback';
  // a symlink must not lead outside the folder
  try {
    const real = fs.realpathSync(full);
    const realRoot = fs.realpathSync(root);
    if (!real.startsWith(realRoot + path.sep)) return null;
  } catch {
    return null;
  }
  return full;
}

/** The codings we have that an Accept-Encoding header allows, the preferred one first. */
export function acceptedEncodings(header: string | undefined): (typeof ENCODINGS)[number][] {
  const q = new Map<string, number>();
  for (const part of (header ?? '').toLowerCase().split(',')) {
    const [name = '', ...params] = part.split(';').map((s) => s.trim());
    const weight = params.find((p) => p.startsWith('q='));
    if (name) q.set(name, weight ? Number(weight.slice(2)) || 0 : 1);
  }
  const of = (name: string) => q.get(name) ?? q.get('*') ?? 0;
  return ENCODINGS.filter(([name]) => of(name) > 0).sort((a, b) => of(b[0]) - of(a[0]));
}

/** If-None-Match against one of our tags; a proxy may have made ours weak (`W/`). */
const matches = (header: string | undefined, etag: string): boolean =>
  !!header &&
  header
    .split(',')
    .map((s) => s.trim().replace(/^W\//, ''))
    .some((s) => s === etag || s === '*');

interface StaticRequest {
  /** the raw request path, without the leading `/` */
  path: string;
  method: string;
  acceptEncoding: string | undefined;
  ifNoneMatch: string | undefined;
}

interface StaticResponse {
  status: 200 | 304;
  headers: Record<string, string>;
  body: Buffer<ArrayBuffer> | null;
}

export class StaticFiles {
  /** file -> tag of its content, valid while size and date stay the same; the bytes are never kept */
  private readonly tags = new Map<string, { size: number; mtimeMs: number; etag: string }>();

  constructor(private readonly root: string) {}

  /** false when the web UI was never built */
  get installed(): boolean {
    return statOf(this.root)?.isDirectory() ?? false;
  }

  /** The answer to a request, or null for a 404. A Range is ignored: the whole file is a valid answer. */
  async serve(req: StaticRequest): Promise<StaticResponse | null> {
    const resolved = resolveStatic(this.root, req.path);
    if (resolved === null) return null;
    const file = resolved === 'fallback' ? path.join(this.root, 'index.html') : resolved;

    const coding = acceptedEncodings(req.acceptEncoding).find(([, suffix]) => isFile(file + suffix));
    const served = coding ? file + coding[1] : file;
    const stat = statOf(served);
    if (!stat?.isFile()) return null;

    let bytes: Buffer<ArrayBuffer> | null = null;
    let tag = this.tags.get(served);
    if (tag?.size !== stat.size || tag.mtimeMs !== stat.mtimeMs) {
      bytes = await fs.promises.readFile(served);
      // of the bytes sent, so each encoding has its own, as a strong tag must
      const etag = `"${createHash('sha256').update(bytes).digest('base64url').slice(0, 22)}"`;
      tag = { size: stat.size, mtimeMs: stat.mtimeMs, etag };
      this.tags.set(served, tag);
    }

    const headers: Record<string, string> = {
      ETag: tag.etag,
      'Cache-Control': 'no-cache',
      Vary: 'Accept-Encoding',
      ...ISOLATION_HEADERS,
    };
    if (matches(req.ifNoneMatch, tag.etag)) return { status: 304, headers, body: null };

    headers['Content-Type'] = MIME[path.extname(file)] || 'application/octet-stream';
    if (coding) headers['Content-Encoding'] = coding[0];
    if (req.method === 'HEAD') {
      headers['Content-Length'] = String(stat.size);
      return { status: 200, headers, body: null };
    }
    bytes ??= await fs.promises.readFile(served);
    headers['Content-Length'] = String(bytes.length);
    return { status: 200, headers, body: bytes };
  }
}
