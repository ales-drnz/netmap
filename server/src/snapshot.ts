// The poll and the public snapshot of the network.
//
// This is the ONLY place where the objects sent to the browser (Snapshot,
// NetNode, ...) are built. Everything in here is visible to every member of the
// network: no public IPs, no `surfaceAddresses`, no tokens. Raw source data
// arrives already sanitized (see `peerInfo` and `statusInfo` in
// sources/ztservice.ts) and here fields are picked one by one — never a spread
// of an object that comes from outside.

import type { NetNode, Pending, Snapshot } from '../../shared/api.js';
import type { Config } from './config.js';
import { BEAT_MS, beatsOf, uptimeOf } from './history/beats.js';
import { detectEvents, detectPending } from './history/events.js';
import { latencyTrend } from './history/latency.js';
import { forgetRemoved } from './history/removed.js';
import { recordSample } from './history/samples.js';
import type { HistoryState } from './history/state.js';
import type { ServiceMonitor } from './services.js';
import { type MetricsSource, netErrorSummary, netTrafficSummary, trafficOf } from './sources/metrics.js';
import {
  isCompleteList,
  isDeleted,
  isOnline,
  type Member,
  memberAddress,
  networkInfo,
  networkName,
  parseMembers,
  pendingInfo,
  versionOf,
  ztFetch,
} from './sources/ztnet.js';
import type { PeerInfo, ZtService } from './sources/ztservice.js';

/** The node before history is added: what can be derived from the poll alone. */
type LiveNode = Omit<NetNode, 'spark' | 'uptime' | 'beats' | 'traffic' | 'latency30' | 'pathsDead'>;

type Listener = (s: Snapshot) => void;

interface SnapshotDeps {
  config: Config;
  state: HistoryState;
  zt: ZtService;
  metrics: MetricsSource;
  services: ServiceMonitor;
  /** clock that tests can replace */
  now?: () => number;
  error?: (...args: unknown[]) => void;
}

/** An authorized ZTNET member, matched with its peer, as a public node. */
function liveNode(cfg: Config, m: Member, p: PeerInfo | null, ctx: LiveContext): LiveNode {
  const { now, peersKnown, hubVersion } = ctx;
  const id = memberAddress(m);
  const name = m.name || id;
  const hub = !!cfg.hubNodeName && (name.toLowerCase() === cfg.hubNodeName || id === cfg.hubNodeName);
  const latencyMs = hub ? 0 : (p?.latency ?? null);
  // the controller doesn't update its own lastSeen: the hub hosts this page,
  // so if you are reading it, it is online by definition
  const online = isOnline(m, cfg.onlineWindowMs, now) || hub;
  // conStatus 1 = online but relayed (no direct path); if it is missing, the
  // ZeroTier service tells us: no physical path = relay
  const relayed =
    online && !hub && (m.conStatus === 1 || (m.conStatus == null && peersKnown && (!p || p.link === 'relay')));
  const idleSec = online && !hub && p?.lastRecv ? Math.max(0, Math.round((now - p.lastRecv) / 1000)) : null;
  const sendSec = online && !hub && p?.lastSend ? Math.max(0, Math.round((now - p.lastSend) / 1000)) : null;
  return {
    latencyMs,
    id,
    name,
    ips: Array.isArray(m.ipAssignments) ? (m.ipAssignments as string[]) : [],
    online,
    relayed,
    // 'lan' = same physical network, 'wan' = direct over the internet, 'relay'
    link: hub ? 'hub' : online ? (relayed ? 'relay' : (p?.link ?? null)) : null,
    // ZeroTier client version, also for relayed nodes
    version: hub ? hubVersion : versionOf(m, p),
    // age of the last packet received from this node, in seconds
    idleSec,
    // Half-open path: we talked to it recently but it hasn't answered in a long
    // time. A node that is quiet because it has nothing to say is quiet in BOTH
    // directions; if only it is quiet, the path is broken and nobody knows yet.
    // Generous threshold (2 minutes) so normal traffic doesn't raise alarms.
    halfOpen: !!(idleSec != null && sendSec != null && idleSec > 120 && sendSec < 30),
    // IPv4 or IPv6 (the family, never the address).
    // the value is the NUMBER 4 or 6: the client is the one writing `IPv4`/`IPv6`
    family: hub ? null : (p?.family ?? null),
    // how many paths it has: 1 means no fallback if that one drops
    paths: hub ? null : (p?.pathsAlive ?? null),
    // free text and colored labels the user already wrote in ZTNET
    note: typeof m.description === 'string' && m.description.trim() ? m.description.trim() : null,
    labels: Array.isArray(m.notations)
      ? m.notations
          .map((x) => (x as { label?: { name?: unknown; color?: unknown } } | null)?.label)
          .filter((l): l is { name: unknown; color?: unknown } => !!l?.name)
          .map((l) => ({ name: String(l.name), color: l.color ? String(l.color) : null }))
      : [],
    // since when it has been a member of the network
    since: Number(m.creationTime) || null,
    lastSeen: m.lastSeen ?? null,
    hub,
  };
}

interface LiveContext {
  now: number;
  /** the ZeroTier service answered with at least one peer */
  peersKnown: boolean;
  hubVersion: string | null;
}

export class SnapshotService {
  private cache: Snapshot;
  private readonly listeners = new Set<Listener>();
  private polling: Promise<void> | null = null;
  private timer: NodeJS.Timeout | undefined;
  private stopped = false;
  /** when ZTNET last gave a complete answer, null if the last poll did not */
  private lastComplete: number | null = null;
  private readonly now: () => number;
  private readonly error: (...args: unknown[]) => void;

  constructor(private readonly deps: SnapshotDeps) {
    this.now = deps.now ?? Date.now;
    this.error = deps.error ?? console.error;
    const { config } = deps;
    this.cache = {
      updatedAt: null,
      networkId: config.networkId,
      networkName: config.networkId,
      net: null,
      links: deps.services.links(this.now()),
      nodes: [],
      events: [],
      error: null,
    };
  }

  get snapshot(): Snapshot {
    return this.cache;
  }

  /** Receives every new snapshot; returns the function to unsubscribe. */
  subscribe(fn: Listener): () => void {
    this.listeners.add(fn);
    return () => {
      this.listeners.delete(fn);
    };
  }

  private publish(): void {
    for (const fn of this.listeners) {
      try {
        fn(this.cache);
      } catch (err) {
        this.error('sending update failed:', (err as Error).message || err);
      }
    }
  }

  /** Polls now, then every `pollSeconds`, until `stop`. */
  start(): void {
    this.stopped = false;
    void this.refresh();
    this.timer = setInterval(() => void this.refresh(), this.deps.config.pollSeconds * 1000);
  }

  /** No more polls; an answer still on its way is dropped. */
  stop(): void {
    this.stopped = true;
    clearInterval(this.timer);
  }

  /**
   * One poll at a time: ZTNET may take longer to answer (10 s) than the interval
   * between polls (from 5 s), and two at once would count every sample twice.
   * Asked again meanwhile, it returns the poll under way.
   */
  refresh(): Promise<void> {
    this.polling ??= this.poll().finally(() => {
      this.polling = null;
    });
    return this.polling;
  }

  /** For `forgetRemoved`: the time covered by this answer and the one before it, null if this one is not complete. */
  private watched(complete: boolean, now: number): number | null {
    const before = this.lastComplete;
    this.lastComplete = complete ? now : null;
    if (!complete) return null;
    // a longer gap is the computer asleep or its clock corrected: nobody was watching
    const longest = 3 * this.deps.config.pollSeconds * 1000;
    return before === null ? 0 : Math.min(Math.max(0, now - before), longest);
  }

  private async poll(): Promise<void> {
    const { config, state, zt, metrics, services } = this.deps;
    try {
      const [network, members] = await Promise.all([
        ztFetch(config, `/network/${config.networkId}`).catch(() => null),
        ztFetch(config, `/network/${config.networkId}/member`),
        zt.refreshPeers(),
        zt.refreshStatus(),
        zt.refreshLocalNetwork(),
        services.probeAll(this.now()),
      ]);
      if (this.stopped) return;
      const now = this.now();
      const list = parseMembers(members).filter((m) => !isDeleted(m));
      const pending: Pending[] = list.filter((m) => m.authorized === false).map((m) => pendingInfo(m, now));
      const ctx: LiveContext = { now, peersKnown: zt.peers.size > 0, hubVersion: zt.status?.version ?? null };
      const all = list
        .filter((m) => m.authorized !== false)
        .map((m) => liveNode(config, m, zt.peers.get(memberAddress(m)) || null, ctx));

      // history is updated for ALL authorized nodes, even those SHOW_OFFLINE
      // hides: if they become visible again, their past is already there
      for (const n of all) recordSample(state, n, now);
      const present = new Set(list.map(memberAddress));
      forgetRemoved(state, present, this.watched(network !== null && isCompleteList(members), now));
      detectEvents(state, all, now, config.spikeMs);
      detectPending(state, pending, now);
      // after recordSample: traffic attaches to nodes that already exist in `history`
      await metrics.refresh(now);
      if (this.stopped) return;

      this.cache = {
        updatedAt: new Date(now).toISOString(),
        networkId: config.networkId,
        networkName: networkName(network, config.networkId),
        net: networkInfo(network),
        links: services.links(now),
        total: all.length,
        pollSeconds: config.pollSeconds,
        // Who asked to join and is waiting. They are not devices of the network and
        // don't belong among the devices: it is a separate list, because the
        // question they raise ("do I let it in?") is different from all the others.
        pending,
        // The state of the NETWORK, not of its nodes: the questions no
        // per-device data can answer.
        health: {
          zt: zt.status,
          local: zt.network,
          localReason: zt.reason,
          bytes: netTrafficSummary(state, metrics.seen, now),
          errors: netErrorSummary(state, metrics.seen, now),
        },
        // the hub stays visible even when offline: the page itself runs on it
        nodes: all
          .filter((n) => config.showOffline || n.online || n.hub)
          .sort((a, b) => (a.online === b.online ? a.name.localeCompare(b.name) : a.online ? -1 : 1))
          .map((n): NetNode => {
            const h = state.history.get(n.id);
            return {
              ...n,
              spark: (h?.lat ?? []).slice(),
              uptime: uptimeOf(h?.beats ?? []),
              beats: beatsOf(h?.beats ?? [], BEAT_MS, now),
              traffic: trafficOf(state, n.id, now),
              // how its latency is today compared to last week
              latency30: latencyTrend(state, n.id, now),
              // Dead paths: read HERE and not with the node's other fields
              // because they come from /metrics, read after those: up there it
              // would be the previous poll's value.
              pathsDead: metrics.deadPaths.get(n.id) ?? null,
            };
          }),
        // the criterion is "have I ever read a counter", not "the server answered":
        // disabled metrics may give a 404 or a 200 with an empty body, and in both
        // cases the page must say they are disabled, not "wait until tomorrow"
        metrics: metrics.seen,
        events: state.events.slice(),
        error: null,
      };
    } catch (err) {
      if (this.stopped) return;
      this.lastComplete = null;
      this.cache = { ...this.cache, error: String((err as Error).message || err) };
      this.error('refresh failed:', (err as Error).message || err);
    }
    this.publish();
  }
}
