// What changed and when, by day. Devices that dropped in the same poll are
// one incident ("3 devices dropped together"), with who below. Access
// requests waiting for authorization come first, with how many they are.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app/addresses.dart';
import '../data/api.dart';
import '../data/live.dart';
import '../data/model.dart';
import '../l10n/app_localizations.dart';
import '../l10n/words.dart';
import '../theme/theme.dart';
import '../widgets/event_row.dart';
import '../widgets/filter_tiles.dart';
import '../widgets/number_hero.dart';
import '../widgets/page_frame.dart';
import '../widgets/page_loading.dart';
import '../widgets/section.dart';
import '../widgets/segmented_list.dart';

/// What happened, ready to be shown: worked out once per snapshot.
class ActivityLog {
  factory ActivityLog(Snapshot snap) {
    // a request that still waits is at the top of the page, not among the events
    final waiting = {for (final p in snap.pending) p.id};
    return ActivityLog._(snap.pending, [
      for (final e in snap.events)
        if (e.kind != EventKind.pending || !waiting.contains(e.id)) e,
    ]);
  }

  ActivityLog._(this.pending, this._events) : _counts = {null: _events.length + pending.length, EventFilter.join: pending.length} {
    for (final e in _events) {
      _counts.update(filterOf(e.kind), (n) => n + 1, ifAbsent: () => 1);
    }
  }

  final List<Pending> pending;
  final List<NetEvent> _events;
  final Map<EventFilter?, int> _counts;
  final _days = <EventFilter?, List<(DateTime, List<NetEvent>)>>{};

  /// null = everything, here and below
  int count(EventFilter? filter) => _counts[filter] ?? 0;

  /// the newest day first
  List<(DateTime day, List<NetEvent> events)> days(EventFilter? filter) =>
      _days[filter] ??= eventsByDay(_events.where((e) => filter == null || filterOf(e.kind) == filter));
}

final activityProvider = Provider<ActivityLog?>((ref) {
  final net = ref.watch(networkProvider);
  return net == null ? null : ActivityLog(net.snap);
});

class ActivityPage extends ConsumerWidget {
  const ActivityPage({super.key, this.filter});

  /// from the address
  final EventFilter? filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final net = ref.watch(networkProvider);
    final log = ref.watch(activityProvider);
    final l = L.of(context);
    if (net == null || log == null) return PageLoading(title: l.navActivity);
    final today = ref.watch(todayProvider);
    final days = log.days(filter);
    final showPending = log.pending.isNotEmpty && (filter == null || filter == EventFilter.join);
    FilterTile<EventFilter?> tile(EventFilter? f, String word) => (value: f, word: word, count: log.count(f), status: null);

    return PageFrame(
      route: '/activity',
      title: l.navActivity,
      pane: [
        Blocks(
          children: [
            FilterTiles<EventFilter?>(
              items: [
                tile(null, l.actAll),
                tile(EventFilter.off, l.actOff),
                tile(EventFilter.on, l.actOn),
                tile(EventFilter.path, l.actPath),
                tile(EventFilter.spike, l.actSpike),
                tile(EventFilter.join, l.actJoin),
              ],
              value: filter,
              // it takes the place of the one before: back leaves the page
              onChanged: (f) => Router.neglect(context, () => context.go(filteredAddress('/activity', f))),
            ),
            if (showPending) NumberHero(value: log.pending.length, label: l.actWaiting, rows: [for (final p in log.pending) _Waiting(p)]),
          ],
        ),
      ],
      content: [
        if (days.isEmpty && !showPending)
          Text(
            log.count(null) == 0 ? l.noEvents : l.actEmptyFilter,
            style: AppText.section.copyWith(color: context.colors.onSurfaceVariant),
          ),
        for (final (i, (day, events)) in days.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : Gaps.section),
            child: _Day(
              title: l.day(day, today),
              events: [
                for (final e in events)
                  EventRow(
                    // the same event keeps its row when the filter changes
                    key: ValueKey((e.kind, e.t, e.id)),
                    event: e,
                    onPressed: switch (e.id) {
                      final id? when net.byId(id) != null => () => context.go('/devices/$id'),
                      _ => null,
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A day and what happened in it, beside its name where there is room.
class _Day extends StatelessWidget {
  const _Day({required this.title, required this.events});
  final String title;
  final List<Widget> events;

  static const double _column = 152;

  @override
  Widget build(BuildContext context) {
    final phone = WindowSize.of(context) == WindowSize.compact;
    final list = SegmentedList(children: events);
    final above = phone || MediaQuery.textScalerOf(context).scale(1) > 1.3;
    // a date is long: "Wednesday," at the size of "Today" is wider than its column
    final l = L.of(context);
    final near = title == l.today || title == l.yesterday;
    final heading = Semantics(
      container: true,
      header: true,
      child: Text(title, style: phone || !near ? AppText.sectionSmall : AppText.section),
    );
    return above
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, spacing: 8, children: [heading, list])
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _column,
                child: Padding(padding: const EdgeInsets.only(top: 8, right: 8), child: heading),
              ),
              Expanded(child: list),
            ],
          );
  }
}

/// A request to enter the network: who, for how long, its id.
class _Waiting extends StatelessWidget {
  const _Waiting(this.request);
  final Pending request;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final p = request;
    final id = Text(p.id, style: AppText.monoSmall);
    // with large text the id goes under the name
    final below = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return Segment(
      child: Row(
        spacing: Gaps.row,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name ?? p.id, style: AppText.name),
                Wrap(
                  spacing: 8,
                  children: [
                    if (p.waitingSec != null) Text(l.actWaitingFor(l.duration(p.waitingSec!)), style: AppText.small),
                    if (p.deauthorized) Text(l.revoked, style: AppText.smallStrong),
                  ],
                ),
                if (below) id,
              ],
            ),
          ),
          if (!below) id,
        ],
      ),
    );
  }
}
