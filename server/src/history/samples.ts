import { BEAT_MS, recordBeat } from './beats.js';
import { LAT_EDGES, latBucket } from './latency.js';
import { dayKey, type HistoryState, histOf, pruneDays, SPARK_SAMPLES } from './state.js';

/** what a node's history needs at every poll */
export interface SampleNode {
  id: string;
  name: string;
  online: boolean;
  relayed: boolean;
  latencyMs: number | null;
}

export function recordSample(state: HistoryState, node: SampleNode, now: number): void {
  const h = histOf(state, node.id, node.name);

  h.lat.push(node.online && !node.relayed ? node.latencyMs : null);
  if (h.lat.length > SPARK_SAMPLES) h.lat.splice(0, h.lat.length - SPARK_SAMPLES);

  // the day's histogram: only for samples with a real latency
  if (node.online && !node.relayed && node.latencyMs != null) {
    const day = dayKey(now);
    let b = h.latDays[day];
    if (!b) {
      b = new Array(LAT_EDGES.length).fill(0);
      h.latDays[day] = b;
    }
    const k = latBucket(node.latencyMs);
    b[k] = (b[k] as number) + 1;
  }

  recordBeat(h.beats, BEAT_MS, node.online, now);

  // the daily histogram is pruned here, not together with traffic: that happens
  // while reading the metrics, which doesn't run when they are disabled
  pruneDays(h.latDays, now);
}
