import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { brotliCompressSync, brotliDecompressSync, gzipSync } from 'node:zlib';
import { serve } from '@hono/node-server';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { Snapshot } from '../../shared/api.js';
import { createApp } from '../src/http.js';
import { acceptedEncodings, resolveStatic } from '../src/static.js';

const snap = (n: number): Snapshot => ({
  updatedAt: `t${n}`,
  networkId: 'x',
  networkName: 'x',
  net: null,
  links: [],
  nodes: [],
  events: [],
  error: null,
});

/** HTTP request with the EXACT path and headers (fetch would normalize the `..` and decode the body) */
function rawGet(
  port: number,
  p: string,
  headers: Record<string, string> = {},
  method = 'GET',
): Promise<{ status: number; headers: http.IncomingHttpHeaders; body: string; bytes: Buffer }> {
  return new Promise((resolve, reject) => {
    const req = http.request({ host: '127.0.0.1', port, path: p, method, headers }, (res) => {
      const chunks: Buffer[] = [];
      res.on('data', (d: Buffer) => chunks.push(d));
      res.on('end', () => {
        const bytes = Buffer.concat(chunks);
        resolve({ status: res.statusCode ?? 0, headers: res.headers, body: bytes.toString('utf8'), bytes });
      });
    });
    req.on('error', reject);
    req.end();
  });
}

const ENGINE = 'wasm '.repeat(500);

describe('HTTP', () => {
  let dir: string;
  let web: string;
  let port: number;
  let server: ReturnType<typeof serve>;
  let current = snap(0);
  const listeners = new Set<(s: Snapshot) => void>();
  const push = (s: Snapshot) => {
    current = s;
    for (const l of listeners) l(s);
  };

  beforeAll(async () => {
    dir = fs.mkdtempSync(path.join(os.tmpdir(), 'netmap-http-'));
    web = path.join(dir, 'app', 'web');
    fs.mkdirSync(path.join(web, 'canvaskit'), { recursive: true });
    fs.writeFileSync(path.join(web, 'index.html'), 'SPA');
    fs.writeFileSync(path.join(web, 'favicon.ico'), 'ico');
    fs.writeFileSync(path.join(web, 'manifest.webmanifest'), '{}');
    fs.writeFileSync(path.join(web, 'main.dart.js'), 'chunk');
    fs.writeFileSync(path.join(web, 'main.dart.wasm'), 'wasm');
    fs.writeFileSync(path.join(web, 'canvaskit/skwasm.wasm'), ENGINE);
    fs.writeFileSync(path.join(web, 'canvaskit/skwasm.wasm.br'), brotliCompressSync(ENGINE));
    fs.writeFileSync(path.join(web, 'canvaskit/skwasm.wasm.gz'), gzipSync(ENGINE));
    fs.writeFileSync(path.join(web, 'index.html.gz'), gzipSync('SPA'));
    fs.writeFileSync(path.join(web, 'version.json'), '{}');
    // secrets outside the served folder
    fs.writeFileSync(path.join(dir, 'secret.txt'), 'SECRET');
    fs.writeFileSync(path.join(dir, 'app', 'secret.txt'), 'SECRET');
    fs.symlinkSync(path.join(dir, 'secret.txt'), path.join(web, 'link.txt'));

    const app = createApp({
      snapshot: () => current,
      subscribe: (fn) => {
        listeners.add(fn);
        return () => listeners.delete(fn);
      },
      webDir: web,
      whoamiTestIp: '',
      heartbeatMs: 200,
    });
    await new Promise<void>((r) => {
      server = serve({ fetch: app.fetch, port: 0, hostname: '127.0.0.1' }, (info) => {
        port = info.port;
        r();
      });
    });
  });

  afterAll(() => {
    server?.close();
    fs.rmSync(dir, { recursive: true, force: true });
  });

  it('/api/nodes and /api/whoami: uncached JSON', async () => {
    const r = await rawGet(port, '/api/nodes?x=1');
    expect(r.headers['content-type']).toBe('application/json; charset=utf-8');
    expect(r.headers['cache-control']).toBe('no-store');
    expect(JSON.parse(r.body).updatedAt).toBe('t0');
    const w = await rawGet(port, '/api/whoami');
    expect(JSON.parse(w.body)).toEqual({ ip: '127.0.0.1' });
  });

  it.each([
    '/../secret.txt',
    '/../../secret.txt',
    '/%2e%2e/secret.txt',
    '/%2e%2e%2fsecret.txt',
    '/..%2fsecret.txt',
    '/a/../../secret.txt',
    '/%2e%2e/%2e%2e/secret.txt',
    '/..%2f..%2fsecret.txt',
    '/..%5c..%5csecret.txt',
    '/%00index.html',
    '/link.txt',
    '/%E0%A4%A',
  ])('no path traversal: %s', async (p) => {
    const r = await rawGet(port, p);
    expect(r.body).not.toContain('SECRET');
  });

  it('static files: right type, always revalidated, cross-origin isolated', async () => {
    const chunk = await rawGet(port, '/main.dart.js');
    expect(chunk.body).toBe('chunk');
    expect(chunk.headers['content-type']).toBe('text/javascript; charset=utf-8');
    expect(chunk.headers['cache-control']).toBe('no-cache');
    expect(chunk.headers['cross-origin-opener-policy']).toBe('same-origin');
    expect(chunk.headers['cross-origin-embedder-policy']).toBe('require-corp');
    for (const p of ['/main.dart.wasm', '/canvaskit/skwasm.wasm']) {
      const w = await rawGet(port, p);
      expect(w.headers['content-type'], p).toBe('application/wasm');
    }
    const ico = await rawGet(port, '/favicon.ico');
    expect(ico.headers['content-type']).toBe('image/x-icon');
    expect(ico.headers['cache-control']).toBe('no-cache');
    const mf = await rawGet(port, '/manifest.webmanifest');
    expect(mf.headers['content-type']).toBe('application/manifest+json');
    const v = await rawGet(port, '/version.json');
    expect(v.headers['content-type']).toBe('application/json; charset=utf-8');
  });

  it('a file already in the browser costs a 304, until it changes', async () => {
    const first = await rawGet(port, '/version.json');
    const etag = first.headers.etag as string;
    expect(etag).toMatch(/^"[\w-]+"$/);
    for (const tag of [etag, `W/${etag}`, `"other", ${etag}`]) {
      const again = await rawGet(port, '/version.json', { 'If-None-Match': tag });
      expect(again.status, tag).toBe(304);
      expect(again.body).toBe('');
      expect(again.headers).toMatchObject({ etag, 'cache-control': 'no-cache', vary: 'Accept-Encoding' });
    }
    // a new release: same name, new content
    fs.writeFileSync(path.join(web, 'version.json'), '{"v":2}');
    const changed = await rawGet(port, '/version.json', { 'If-None-Match': etag });
    expect(changed.status).toBe(200);
    expect(changed.body).toBe('{"v":2}');
    expect(changed.headers.etag).not.toBe(etag);
    // the page of the SPA too, whatever the route
    const page = await rawGet(port, '/devices');
    expect((await rawGet(port, '/map', { 'If-None-Match': page.headers.etag as string })).status).toBe(304);
  });

  it('sends the compressed copy the browser accepts, with the type of the file', async () => {
    const p = '/canvaskit/skwasm.wasm';
    const br = await rawGet(port, p, { 'Accept-Encoding': 'gzip, deflate, br, zstd' });
    expect(br.headers).toMatchObject({
      'content-encoding': 'br',
      'content-type': 'application/wasm',
      'content-length': String(br.bytes.length),
      vary: 'Accept-Encoding',
    });
    expect(brotliDecompressSync(br.bytes).toString()).toBe(ENGINE);
    // plain HTTP: browsers offer gzip only
    const gz = await rawGet(port, p, { 'Accept-Encoding': 'gzip, deflate' });
    expect(gz.headers['content-encoding']).toBe('gzip');
    const plain = await rawGet(port, p);
    expect(plain.headers['content-encoding']).toBeUndefined();
    expect(plain.headers['content-length']).toBe(String(ENGINE.length));
    expect(plain.body).toBe(ENGINE);
    // three representations, three tags: one never validates another
    expect(new Set([br, gz, plain].map((r) => r.headers.etag)).size).toBe(3);
    const other = await rawGet(port, p, {
      'Accept-Encoding': 'gzip',
      'If-None-Match': br.headers.etag as string,
    });
    expect(other.status).toBe(200);
  });

  it('no compressed copy, or not that one: falls back to what there is', async () => {
    const js = await rawGet(port, '/main.dart.js', { 'Accept-Encoding': 'br, gzip' });
    expect(js.headers['content-encoding']).toBeUndefined();
    expect(js.body).toBe('chunk');
    const page = await rawGet(port, '/devices', { 'Accept-Encoding': 'br, gzip' });
    expect(page.headers['content-encoding']).toBe('gzip');
    expect(page.headers['content-type']).toBe('text/html; charset=utf-8');
  });

  it('HEAD: the headers of the GET, without the body; Range: the whole file', async () => {
    const p = '/canvaskit/skwasm.wasm';
    for (const enc of ['br', 'identity']) {
      const get = await rawGet(port, p, { 'Accept-Encoding': enc });
      const head = await rawGet(port, p, { 'Accept-Encoding': enc }, 'HEAD');
      expect(head.status).toBe(200);
      expect(head.bytes).toHaveLength(0);
      for (const h of ['content-length', 'content-type', 'content-encoding', 'etag', 'vary'])
        expect(head.headers[h], `${enc} ${h}`).toBe(get.headers[h]);
    }
    const range = await rawGet(port, p, { Range: 'bytes=0-3' });
    expect(range.status).toBe(200);
    expect(range.body).toBe(ENGINE);
  });

  it('a snapshot is written once, for every request and every stream', async () => {
    let writes = 0;
    const counted = Object.assign(snap(7), {
      toJSON() {
        writes++;
        return snap(7);
      },
    });
    const app = createApp({ snapshot: () => counted, subscribe: () => () => {}, webDir: web, whoamiTestIp: '' });
    for (let i = 0; i < 3; i++)
      expect(await (await app.request('/api/nodes')).json()).toMatchObject({ updatedAt: 't7' });
    expect(writes).toBe(1);
  });

  it('SPA fallback for paths that are not files', async () => {
    for (const p of ['/', '/devices', '/map?d=abc']) {
      const r = await rawGet(port, p);
      expect(r.status, p).toBe(200);
      expect(r.body, p).toBe('SPA');
      expect(r.headers['content-type']).toBe('text/html; charset=utf-8');
      expect(r.headers['cache-control']).toBe('no-cache');
      expect(r.headers['cross-origin-opener-policy']).toBe('same-origin');
    }
    const missing = await rawGet(port, '/missing.js');
    expect(missing.body).toBe('SPA');
  });

  it('unknown API paths are a 404, not the SPA', async () => {
    const r = await rawGet(port, '/api/nope');
    expect(r.status).toBe(404);
    expect(r.body).toBe('Not found');
  });

  it('missing web folder: 404 with an explanation', async () => {
    const app = createApp({
      snapshot: () => current,
      subscribe: () => () => {},
      webDir: path.join(dir, 'nope'),
      whoamiTestIp: '',
    });
    const r = await app.request('/');
    expect(r.status).toBe(404);
    expect(await r.text()).toMatch(/web/i);
  });

  it('/api/stream: snapshot right away, then on every refresh, heartbeat, cleanup on close', async () => {
    const ac = new AbortController();
    const res = await fetch(`http://127.0.0.1:${port}/api/stream`, { signal: ac.signal });
    expect(res.headers.get('content-type')).toBe('text/event-stream');
    const reader = (res.body as ReadableStream<Uint8Array>).getReader();
    const dec = new TextDecoder();
    let buf = '';
    const readUntil = async (needle: string) => {
      while (!buf.includes(needle)) {
        const { value, done } = await reader.read();
        if (done) throw new Error('stream closed');
        buf += dec.decode(value);
      }
    };
    await readUntil('\n\n');
    expect(buf).toMatch(/^event: snapshot\ndata: \{"updatedAt":"t0"/);
    expect(listeners.size).toBe(1);
    push(snap(1));
    await readUntil('"t1"');
    await readUntil(': ping');
    ac.abort();
    await reader.cancel().catch(() => {});
    for (let i = 0; i < 50 && listeners.size; i++) await new Promise((r) => setTimeout(r, 20));
    expect(listeners.size).toBe(0);
  });
});

describe('path resolution (pure)', () => {
  it('resolveStatic rejects .., NUL, backslashes and broken encodings', () => {
    expect(resolveStatic('/srv/web', '../x')).toBeNull();
    expect(resolveStatic('/srv/web', '%2e%2e/x')).toBeNull();
    expect(resolveStatic('/srv/web', 'a\\..\\x')).toBeNull();
    expect(resolveStatic('/srv/web', '%00')).toBeNull();
    expect(resolveStatic('/srv/web', '%E0%A4%A')).toBeNull();
    expect(resolveStatic('/srv/web', '')).toBe('fallback');
    expect(resolveStatic('/srv/web', 'route/x')).toBe('fallback');
  });

  it('acceptedEncodings: weights, refusals and the wildcard', () => {
    const names = (h?: string) => acceptedEncodings(h).map(([n]) => n);
    expect(names(undefined)).toEqual([]);
    expect(names('gzip, br')).toEqual(['br', 'gzip']);
    expect(names('br;q=0.5, gzip;q=0.8')).toEqual(['gzip', 'br']);
    expect(names('br;q=0, *')).toEqual(['gzip']);
    expect(names('identity, zstd')).toEqual([]);
  });
});
