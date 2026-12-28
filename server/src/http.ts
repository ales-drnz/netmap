// HTTP: the two public APIs, the SSE stream, the service icons and the web UI
// (a static SPA, see static.ts).

import { Hono } from 'hono';
import { streamSSE } from 'hono/streaming';
import type { Snapshot, WhoAmI } from '../../shared/api.js';
import { StaticFiles } from './static.js';

interface HttpDeps {
  snapshot: () => Snapshot;
  subscribe: (fn: (s: Snapshot) => void) => () => void;
  /** the built web UI (app/build/web) */
  webDir: string;
  /** '' = use the connection's real address */
  whoamiTestIp: string;
  /** the icon of the service at an index of the configuration, if any */
  serviceIcon?: (index: number) => { type: string; bytes: Buffer } | null;
  heartbeatMs?: number;
}

/** the part of `c.env` that @hono/node-server provides */
interface NodeBindings {
  incoming?: { url?: string; socket?: { remoteAddress?: string } };
}

const JSON_HEADERS = { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' };

/** raw request path, before any URL-parser normalization */
function rawPathOf(env: NodeBindings | undefined, url: string): string {
  const raw = env?.incoming?.url;
  if (raw) return raw;
  const u = new URL(url);
  return u.pathname + u.search;
}

export function createApp(deps: HttpDeps): Hono<{ Bindings: NodeBindings }> {
  const app = new Hono<{ Bindings: NodeBindings }>();
  const heartbeatMs = deps.heartbeatMs ?? 25_000;
  const files = new StaticFiles(deps.webDir);

  // written once per snapshot, for every request and every open stream: a poll
  // makes a new object and never changes the one it published
  let written: { snapshot: Snapshot; json: string } | null = null;
  const jsonOf = (snapshot: Snapshot): string => {
    if (written?.snapshot !== snapshot) written = { snapshot, json: JSON.stringify(snapshot) };
    return written.json;
  };

  app.all('/api/nodes', (c) => c.body(jsonOf(deps.snapshot()), 200, JSON_HEADERS));

  app.all('/api/whoami', (c) => {
    // traffic arrives over the ZeroTier interface, so the connection's source IP
    // IS the visitor's ZeroTier IP: matching it against the members is enough
    const ip = (deps.whoamiTestIp || c.env?.incoming?.socket?.remoteAddress || '').replace(/^::ffff:/, '');
    const me = deps.snapshot().nodes.find((n) => n.ips.includes(ip)) || null;
    const body: WhoAmI = me ? { ip, name: me.name, id: me.id } : { ip };
    return c.body(JSON.stringify(body), 200, JSON_HEADERS);
  });

  // Server-Sent Events: the current snapshot as soon as a client connects, then
  // a new one after every poll. The periodic comment keeps the connection alive
  // through proxies that close idle ones.
  app.get('/api/stream', (c) =>
    streamSSE(c, async (stream) => {
      let unsubscribe = () => {};
      let heartbeat: ReturnType<typeof setInterval> | undefined;
      const closed = new Promise<void>((resolve) => {
        stream.onAbort(() => {
          clearInterval(heartbeat);
          unsubscribe();
          resolve();
        });
      });
      const send = (s: Snapshot) => {
        stream.writeSSE({ event: 'snapshot', data: jsonOf(s) }).catch(() => {});
      };
      send(deps.snapshot());
      if (stream.aborted || stream.closed) return;
      unsubscribe = deps.subscribe(send);
      heartbeat = setInterval(() => {
        stream.write(': ping\n\n').catch(() => {});
      }, heartbeatMs);
      await closed;
    }),
  );

  // service icons, fetched by the server from each service (see icons.ts):
  // the URL carries a content hash, so the browser may keep them
  app.get('/api/services/:index/icon', (c) => {
    const index = Number(c.req.param('index'));
    const icon = Number.isInteger(index) && index >= 0 ? deps.serviceIcon?.(index) : null;
    if (!icon) return c.body('Not found', 404, { 'Content-Type': 'text/plain; charset=utf-8' });
    return c.body(new Uint8Array(icon.bytes), 200, {
      'Content-Type': icon.type,
      'Cache-Control': 'public, max-age=86400',
      'X-Content-Type-Options': 'nosniff',
      'Content-Security-Policy': "default-src 'none'",
      'Cross-Origin-Resource-Policy': 'same-origin',
    });
  });

  // unknown API paths are a real 404, never the SPA page
  app.all('/api/*', (c) => c.body('Not found', 404, { 'Content-Type': 'text/plain; charset=utf-8' }));

  app.get('*', async (c) => {
    if (!files.installed) {
      return c.text('Web UI not installed (missing folder: build the Flutter app first: npm run build:web).', 404);
    }
    const res = await files.serve({
      path: rawPathOf(c.env, c.req.url).replace(/^\/+/, ''),
      method: c.req.raw.method,
      acceptEncoding: c.req.header('accept-encoding'),
      ifNoneMatch: c.req.header('if-none-match'),
    });
    if (!res) return c.text('Not found', 404);
    return new Response(res.body, res);
  });

  return app;
}
