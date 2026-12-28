// Availability over the last 24 hours: checks counted in time-aligned buckets,
// so the ticks of every device (and of every service) cover the same windows
// and can be compared.

import { type Beat, DAY_MS } from './state.js';

/** devices: 60 ticks of 24 minutes */
export const BEAT_MS = DAY_MS / 60;
/** services: 24 ticks of one hour */
export const HOUR_MS = DAY_MS / 24;

export function recordBeat(beats: Beat[], bucketMs: number, up: boolean, now: number): void {
  const t = Math.floor(now / bucketMs) * bucketMs;
  const last = beats.at(-1);
  if (last?.t === t) {
    last.tot++;
    if (up) last.up++;
  } else beats.push({ t, up: up ? 1 : 0, tot: 1 });
  while ((beats[0] as Beat).t < now - DAY_MS) beats.shift();
}

// Oldest first, ending with the current bucket. Windows without data (server
// just started) stay `null` and the browser draws them empty, instead of
// faking full uptime.
export function beatsOf(beats: readonly Beat[], bucketMs: number, now: number): (number | null)[] {
  const byT = new Map(beats.map((b) => [b.t, b]));
  const cur = Math.floor(now / bucketMs) * bucketMs;
  const out: (number | null)[] = [];
  for (let t = cur - DAY_MS + bucketMs; t <= cur; t += bucketMs) {
    const b = byT.get(t);
    out.push(b?.tot ? Math.round((b.up / b.tot) * 100) / 100 : null);
  }
  return out;
}

/** fraction of successful checks; null until there is at least one */
export function uptimeOf(beats: readonly Beat[]): number | null {
  let up = 0;
  let tot = 0;
  for (const b of beats) {
    up += b.up;
    tot += b.tot;
  }
  return tot ? up / tot : null;
}
