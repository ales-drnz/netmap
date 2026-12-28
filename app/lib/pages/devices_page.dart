// Every device: search, filter by link, grouped by person.
// Wide windows show the list and the selected device side by side (never an
// empty pane); in a narrow one the device opens on its own page
// (/devices/<id>).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../data/live.dart';
import '../data/model.dart';
import '../data/status.dart';
import '../l10n/app_localizations.dart';
import '../l10n/words.dart';
import '../theme/theme.dart';
import '../widgets/device_row.dart';
import '../widgets/filter_tiles.dart';
import '../widgets/icon_action.dart';
import '../widgets/page_frame.dart';
import '../widgets/page_loading.dart';
import '../widgets/section.dart';
import '../widgets/segmented_list.dart';
import 'device_detail.dart';

class DevicesPage extends ConsumerStatefulWidget {
  const DevicesPage({super.key, this.selected});
  final String? selected;

  @override
  ConsumerState<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends ConsumerState<DevicesPage> {
  final _query = TextEditingController();
  DeviceStatus? _filter;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _match(Device d, String q) {
    if (_filter != null && d.status != _filter) return false;
    if (q.isEmpty) return true;
    return d.name.toLowerCase().contains(q) || d.ownerLabel.toLowerCase().contains(q) || d.node.ips.any((ip) => ip.contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final net = ref.watch(networkProvider);
    final l = L.of(context);
    final wide = WindowSize.of(context) == WindowSize.expanded;
    if (net == null) return PageLoading(title: l.navDevices);
    final selected = widget.selected;

    // narrow, with a device chosen: the device is the page
    if (!wide && selected != null) {
      return PageFrame(
        title: l.navDevices,
        showTitle: false,
        lead: Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => context.go('/devices'),
            icon: const Icon(Symbols.arrow_back_rounded),
            label: Text(l.back),
          ),
        ),
        content: [DeviceDetail(id: selected, key: ValueKey(selected))],
      );
    }

    // wide, nothing chosen: show yourself (or the first device), so the pane is never empty
    if (wide && selected == null && net.devices.isNotEmpty) {
      final first = net.me?.id ?? net.devices.first.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/devices/$first');
      });
    }

    final q = _query.text.trim().toLowerCase();
    final groups = [
      for (final p in net.people)
        if (p.devices.where((d) => _match(d, q)).toList() case final ds when ds.isNotEmpty) (p.label, ds),
    ];
    return PageFrame(
      title: l.navDevices,
      contentKey: ValueKey(selected),
      pane: [
        _controls(context, net.counts),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
            child: Text(l.devNone, style: AppText.section),
          ),
        for (final (person, ds) in groups) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: SectionHeader(person, trailing: l.onlineOf(ds.where((d) => d.online).length, ds.length)),
          ),
          SegmentedList(
            children: [
              for (final d in ds)
                DeviceRow(
                  key: ValueKey(d.id),
                  device: d,
                  you: d.id == net.me?.id,
                  selected: wide && d.id == selected,
                  onPressed: () => context.go('/devices/${d.id}'),
                ),
            ],
          ),
        ],
      ],
      content: [if (wide && selected != null) DeviceDetail(id: selected)],
    );
  }

  Widget _controls(BuildContext context, Counts counts) {
    final l = L.of(context);
    return Blocks(
      children: [
        SearchBar(
          controller: _query,
          hintText: l.devSearch,
          leading: const Icon(Symbols.search_rounded),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStatePropertyAll(context.colors.surfaceContainer),
          onChanged: (_) => setState(() {}),
          trailing: [
            if (_query.text.isNotEmpty) IconAction(icon: Symbols.close_rounded, tooltip: l.clear, onPressed: () => setState(_query.clear)),
          ],
        ),
        FilterTiles<DeviceStatus?>(
          items: [
            (value: null, word: l.actAll, count: counts.total, status: null),
            // only the states some device is in (and the one picked, so it can be undone)
            for (final s in DeviceStatus.values)
              if (counts.of(s) > 0 || s == _filter) (value: s, word: l.status(s), count: counts.of(s), status: s),
          ],
          value: _filter,
          onChanged: (s) => setState(() => _filter = s),
        ),
      ],
    );
  }
}
