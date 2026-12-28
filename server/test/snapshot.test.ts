import fs from 'node:fs';
import http from 'node:http';
import type { AddressInfo } from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { loadConfig } from '../src/config.js';
import { createState, histOf } from '../src/history/state.js';
import { HistoryStore } from '../src/history/store.js';
import { ServiceMonitor } from '../src/services.js';
import { SnapshotService } from '../src/snapshot.js';
import { MetricsSource } from '../src/sources/metrics.js';
import { ZtService } from '../src/sources/ztservice.js';

const ID = 'aaaaaaaaaa';
const wait = (ms: number) => new Promise((r) => setTimeout(r, ms));

describe('polls', () => {
  /** answers held back until `release` */
  let held: (() => void)[] = [];
  let ztnet: http.Server;
  let polls: SnapshotService;
  const state = createState();

  const release = () => {
    for (const answer of held.splice(0)) answer();
  };
  const untilHeld = async (n: number) => {
    for (let i = 0; i < 200 && held.length < n; i++) await wait(10);
    expect(held).toHaveLength(n);
  };

  beforeEach(async () => {
    held = [];
    state.history.clear();
    ztnet = http.createServer((req, res) => {
      const body = req.url?.endsWith('/member') ? [{ id: ID, name: 'pc', online: true, authorized: true }] : {};
      held.push(() => res.end(JSON.stringify(body)));
    });
    await new Promise<void>((r) => ztnet.listen(0, '127.0.0.1', r));
    const config = loadConfig(
      {
        ZTNET_URL: `http://127.0.0.1:${(ztnet.address() as AddressInfo).port}`,
        ZTNET_API_TOKEN: 't',
        ZTNET_NETWORK_ID: 'n',
      },
      {
        log: () => {},
        readAuthtoken: () => {
          throw new Error('none');
        },
      },
    );
    polls = new SnapshotService({
      // shorter than the settings allow: many ticks while ZTNET is slow
      config: { ...config, pollSeconds: 0.02 },
      state,
      zt: new ZtService(config),
      metrics: new MetricsSource(config, state),
      services: new ServiceMonitor([], state),
      error: () => {},
    });
  });

  afterEach(() => {
    polls.stop();
    release();
    ztnet.closeAllConnections();
    ztnet.close();
  });

  const samples = () => state.history.get(ID)?.beats.reduce((n, b) => n + b.tot, 0) ?? 0;

  it('a slow ZTNET never gets two polls at once, and each poll counts once', async () => {
    polls.start();
    await untilHeld(2); // the network and its members
    await wait(150);
    expect(held).toHaveLength(2);
    expect(polls.refresh()).toBe(polls.refresh());
    const done = polls.refresh();
    release();
    await done;
    expect(samples()).toBe(1);
    expect(polls.snapshot.nodes.map((n) => n.name)).toEqual(['pc']);
    // and the next one starts by itself
    await untilHeld(2);
  });

  it('stop: no more polls, and the one under way leaves no trace', async () => {
    let published = 0;
    polls.subscribe(() => published++);
    polls.start();
    await untilHeld(2);
    const last = polls.refresh();
    polls.stop();
    release();
    await last;
    await wait(100);
    expect(held).toHaveLength(0);
    expect(samples()).toBe(0);
    expect(published).toBe(0);
    expect(polls.snapshot.updatedAt).toBeNull();
  });
});

describe('members removed from ZTNET', () => {
  const GONE = 'bbbbbbbbbb';
  const DAY = 864e5;
  const pc = { id: ID, name: 'pc', online: true, authorized: true };
  const gone = { ...pc, id: GONE, name: 'gone' };

  let ztnet: http.Server;
  let url: string;
  /** what ZTNET answers: the members, or an HTTP error */
  let members: unknown = [];
  let networkFails = false;
  let now: number;
  let state = createState();
  let polls: SnapshotService;

  /** a server just started, on the history given (one poll an hour, to go through the days quickly) */
  const boot = (from = createState()) => {
    state = from;
    const config = loadConfig(
      { ZTNET_URL: url, ZTNET_API_TOKEN: 't', ZTNET_NETWORK_ID: 'n', POLL_SECONDS: '3600' },
      { log: () => {}, readAuthtoken: () => '' },
    );
    polls = new SnapshotService({
      config,
      state,
      zt: new ZtService(config),
      metrics: new MetricsSource(config, state),
      services: new ServiceMonitor([], state),
      now: () => now,
      error: () => {},
    });
  };
  const pollFor = async (days: number, answer: unknown) => {
    members = answer;
    for (let h = 0; h < days * 24; h++) {
      now += 3600e3;
      await polls.refresh();
    }
  };
  const kept = () => state.history.has(GONE);

  beforeEach(async () => {
    now = Date.UTC(2026, 0, 1);
    networkFails = false;
    ztnet = http.createServer((req, res) => {
      const list = req.url?.endsWith('/member');
      if (list ? members === 'down' : networkFails) res.statusCode = 500;
      res.end(JSON.stringify(list ? members : {}));
    });
    await new Promise<void>((r) => ztnet.listen(0, '127.0.0.1', r));
    url = `http://127.0.0.1:${(ztnet.address() as AddressInfo).port}`;
    boot();
    await pollFor(1 / 24, [pc, gone]);
  });
  afterEach(() => {
    ztnet.closeAllConnections();
    ztnet.close();
  });

  it('forgotten after 30 days of answers without it, not before', async () => {
    await pollFor(30, [pc]);
    expect(kept()).toBe(true); // 30 days minus the hour of the first answer
    await pollFor(1 / 24, [pc]);
    expect(kept()).toBe(false);
    expect(state.history.has(ID)).toBe(true);
  });

  it('flagged as deleted counts as removed; no longer authorized does not', async () => {
    await pollFor(31, [pc, { ...gone, authorized: false }]);
    expect(kept()).toBe(true);
    await pollFor(31, [pc, { ...gone, deleted: true }]);
    expect(kept()).toBe(false);
  });

  it('a member that comes back keeps its history, and the count starts over', async () => {
    await pollFor(29, [pc]);
    await pollFor(1 / 24, [pc, gone]);
    await pollFor(29, [pc]);
    expect(kept()).toBe(true);
  });

  it.each([
    ['failed', 'down'],
    ['empty', []],
    ['an error object', { error: 'x' }],
    ['partly unreadable', [pc, null]],
    ['with a member without an id', [pc, {}]],
    ['with ids of another form', [{ ...pc, id: 'cmember0001' }]],
    ['with one id of another form', [pc, { ...pc, id: 42 }]],
  ])('an answer %s is never a removal', async (_, answer) => {
    await pollFor(40, answer);
    expect(kept()).toBe(true);
    expect(state.history.get(GONE)?.absentMs).toBeUndefined();
    // nor does it make an absence already started longer
    await pollFor(1, [pc]);
    const before = state.history.get(GONE)?.absentMs;
    await pollFor(40, answer);
    await pollFor(1 / 24, [pc]);
    expect(state.history.get(GONE)?.absentMs).toBe(before);
  });

  it('the network itself unanswered: the poll does not count', async () => {
    networkFails = true;
    await pollFor(40, [pc]);
    expect(kept()).toBe(true);
    expect(state.history.get(GONE)?.absentMs).toBeUndefined();
  });

  it('time with the server off, or the computer asleep, does not count', async () => {
    await pollFor(1, [pc]);
    now += 100 * DAY; // asleep: the same process goes on
    await pollFor(1 / 24, [pc]);
    expect(state.history.get(GONE)?.absentMs).toBeLessThan(2 * DAY);

    // off: saved, and read again long after
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'netmap-removed-'));
    const file = path.join(dir, 'history.json');
    const quiet = { log: () => {}, error: () => {} };
    const store = new HistoryStore(file, state, quiet);
    store.load(now);
    store.save();
    const before = state.history.get(GONE)?.absentMs;
    now += 100 * DAY;
    const later = createState();
    new HistoryStore(file, later, quiet).load(now);
    fs.rmSync(dir, { recursive: true, force: true });
    boot(later);
    await pollFor(1 / 24, [pc]);
    expect(state.history.get(GONE)?.absentMs).toBe(before);
    // and it goes on from there
    await pollFor(29, [pc]);
    expect(kept()).toBe(false);
  });

  it('a clock that jumps, ahead or behind, is not time gone by', async () => {
    await pollFor(1, [pc]);
    for (const jump of [40 * DAY, 3650 * DAY, -20 * DAY]) {
      now += jump;
      await polls.refresh();
      now -= jump;
      await polls.refresh();
    }
    expect(kept()).toBe(true);
    expect(state.history.get(GONE)?.absentMs).toBeLessThan(2 * DAY);
  });

  it('a history from 0.1.0, without the count, starts from zero', async () => {
    const old = createState();
    histOf(old, GONE, 'gone');
    now += 400 * DAY;
    boot(old);
    await pollFor(1 / 24, [pc]);
    expect(state.history.get(GONE)?.absentMs).toBe(0);
  });
});
