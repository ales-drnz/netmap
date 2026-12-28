// What changed and when, by day. Devices that dropped in the same poll are
// one incident ("3 devices dropped together"), with who below. Access
// requests waiting for authorization come first, with how many they are.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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

class ActivityPage extends ConsumerStatefulWidget {
  const ActivityPage({super.key, this.filter});
  final EventFilter? filter;

  @override
  ConsumerState<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends ConsumerState<ActivityPage> {
  late EventFilter? _filter = widget.filter;

  @override
  Widget build(BuildContext context) {
    final net = ref.watch(networkProvider);
    final l = L.of(context);
    if (net == null) return PageLoading(title: l.navActivity);
    final pending = net.snap.pending;
    final waiting = {for (final p in pending) p.id};
    final events = net.snap.events.where((e) => !(e.kind == EventKind.pending && waiting.contains(e.id))).toList();
    int count(EventFilter f) => events.where((e) => filterOf(e.kind) == f).length + (f == EventFilter.join ? pending.length : 0);
    FilterTile<EventFilter?> tile(EventFilter f, String word) => (value: f, word: word, count: count(f), status: null);
    final days = eventsByDay(events.where((e) => _filter == null || filterOf(e.kind) == _filter));
    final showPending = pending.isNotEmpty && (_filter == null || _filter == EventFilter.join);

    return PageFrame(
      title: l.navActivity,
      pane: [
        Blocks(
          children: [
            FilterTiles<EventFilter?>(
              items: [
                (value: null, word: l.actAll, count: events.length + pending.length, status: null),
                tile(EventFilter.off, l.actOff),
                tile(EventFilter.on, l.actOn),
                tile(EventFilter.path, l.actPath),
                tile(EventFilter.spike, l.actSpike),
                tile(EventFilter.join, l.actJoin),
              ],
              value: _filter,
              onChanged: (f) => setState(() => _filter = f),
            ),
            if (showPending) NumberHero(value: pending.length, label: l.actWaiting, rows: [for (final p in pending) _Waiting(p)]),
          ],
        ),
      ],
      content: [
        if (days.isEmpty && !showPending)
          Text(_filter == null ? l.noEvents : l.actEmptyFilter, style: AppText.section.copyWith(color: context.colors.onSurfaceVariant))
        else
          for (final (i, (day, es)) in days.indexed)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(l.day(day, ref.watch(todayProvider)), style: AppText.section, first: i == 0),
                SegmentedList(
                  children: [
                    for (final e in es)
                      EventRow(event: e, onPressed: e.id != null && net.byId(e.id!) != null ? () => context.go('/devices/${e.id}') : null),
                  ],
                ),
              ],
            ),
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
              ],
            ),
          ),
          Text(p.id, style: AppText.monoSmall),
        ],
      ),
    );
  }
}
