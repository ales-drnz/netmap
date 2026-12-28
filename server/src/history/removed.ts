// The history of a device removed from ZTNET is forgotten after 30 days.
//
// Deleting is final, so only absence that was SEEN counts: the time between two
// complete answers of ZTNET in a row, both without the member. A failed or
// partial answer, a restart or a pause of the server adds nothing, however long
// it lasted, and a member that comes back keeps its history.

import { DAY_MS, HISTORY_DAYS, type HistoryState } from './state.js';

/**
 * [present]: ids of the members in the answer. [watchedMs]: time since the
 * previous complete answer, 0 if there is none to continue from, null when this
 * answer is not complete and proves nothing about who is missing.
 */
export function forgetRemoved(state: HistoryState, present: ReadonlySet<string>, watchedMs: number | null): void {
  for (const [id, h] of state.history) {
    if (present.has(id)) delete h.absentMs;
    else if (watchedMs !== null) {
      h.absentMs = h.absentMs === undefined ? 0 : h.absentMs + watchedMs;
      if (h.absentMs >= HISTORY_DAYS * DAY_MS) state.history.delete(id);
    }
  }
}
