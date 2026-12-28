// Every device: search, filter by link, grouped by person.
// Wide windows show the list and the selected device side by side (never an
// empty pane); in a narrow one the device opens on its own page
// (/devices/<id>).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../app/addresses.dart';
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
import '../widgets/pressable.dart';
import '../widgets/section.dart';
import '../widgets/segmented_list.dart';
import '../widgets/tone_block.dart';
import 'device_detail.dart';

class DevicesPage extends ConsumerStatefulWidget {
  const DevicesPage({super.key, this.selected, this.filter});
  final String? selected;

  /// from the address, when the page opens
  final DeviceStatus? filter;

  @override
  ConsumerState<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends ConsumerState<DevicesPage> {
  final _query = TextEditingController();
  late DeviceStatus? _filter = widget.filter;

  /// the list, or a device beside it or in its place, with the filter
  String _address([String? id]) => filteredAddress(id == null ? '/devices' : '/devices/$id', _filter);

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
    final size = WindowSize.of(context);
    final wide = size == WindowSize.expanded;
    if (net == null) return PageLoading(title: l.navDevices);

    // narrow, with a device chosen: the device is the page
    if (!wide && widget.selected != null) {
      final id = widget.selected!;
      return PageFrame(
        // its own scroll, from the start; the list finds its place again
        key: ValueKey(id),
        title: l.navDevices,
        showTitle: false,
        lead: _Back(to: _address()),
        content: [Arrive(child: DeviceDetail(id: id))],
      );
    }

    // wide, nothing chosen: show yourself (or the first device), so the pane is never empty
    // (while it may still be known who you are, nobody else)
    final waiting = ref.watch(liveProvider.select((s) => s.waitingForMe));
    final selected = widget.selected ?? (wide ? net.me?.id ?? (waiting ? null : net.devices.firstOrNull?.id) : null);
    if (selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // it takes the place of /devices in the history: "back" would only come here again
        if (context.mounted) Router.neglect(context, () => context.go(_address(selected)));
      });
    }

    final q = _query.text.trim().toLowerCase();
    final groups = [
      for (final p in net.people)
        if (p.devices.where((d) => _match(d, q)).toList() case final ds when ds.isNotEmpty)
          _Person(key: ValueKey(p.key), name: p.label, devices: ds, me: net.me?.id, selected: selected, address: _address),
    ];
    return PageFrame(
      route: '/devices',
      title: l.navDevices,
      contentKey: ValueKey(selected),
      pane: [
        _controls(context, net.counts),
        if (groups.isEmpty)
          NoDevice(_query.text.trim())
        else if (size == WindowSize.medium && _twoFit(context))
          for (var i = 0; i < groups.length; i += 2)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Gaps.row,
              children: [
                Expanded(child: groups[i]),
                Expanded(child: i + 1 < groups.length ? groups[i + 1] : const SizedBox()),
              ],
            )
        else
          ...groups,
      ],
      content: [if (selected != null) DeviceDetail(id: selected)],
    );
  }

  /// with large text two columns have no room for the names
  static bool _twoFit(BuildContext context) {
    final g = PageGeometry.of(context);
    return (g.width - 2 * g.edge - Gaps.row) / 2 >= MediaQuery.textScalerOf(context).scale(260);
  }

  Widget _controls(BuildContext context, Counts counts) {
    final l = L.of(context);
    return Blocks(
      children: [
        // it scrolls too: its place is not the page's
        _SearchField(key: const PageStorageKey('search'), controller: _query, onChanged: () => setState(() {})),
        FilterTiles<DeviceStatus?>(
          items: [
            (value: null, word: l.actAll, count: counts.total, status: null),
            // only the states some device is in (and the one picked, so it can be undone)
            for (final s in DeviceStatus.values)
              if (counts.of(s) > 0 || s == _filter) (value: s, word: l.status(s), count: counts.of(s), status: s),
          ],
          value: _filter,
          onChanged: (s) {
            setState(() => _filter = s);
            // it takes the place of the one before: back does not go through them
            Router.neglect(context, () => context.go(_address(widget.selected)));
          },
        ),
      ],
    );
  }
}

/// A person and their devices. One child of the page's list, so that only the
/// people in view are built.
class _Person extends StatelessWidget {
  const _Person({super.key, required this.name, required this.devices, required this.address, this.me, this.selected});
  final String name;
  final List<Device> devices;

  /// of a device
  final String Function(String id) address;

  /// the ids of your own device and of the open one
  final String? me;
  final String? selected;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: Gaps.row,
          children: [
            Expanded(
              child: Semantics(container: true, header: true, child: Text(name, style: AppText.title)),
            ),
            // short: it wraps only with very large text
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(
                L.of(context).onlineOf(devices.where((d) => d.online).length, devices.length),
                textAlign: TextAlign.end,
                style: AppText.body.copyWith(color: context.dim),
              ),
            ),
          ],
        ),
      ),
      SegmentedList(
        children: [
          for (final d in devices)
            DeviceRow(
              key: ValueKey(d.id),
              device: d,
              you: d.id == me,
              selected: d.id == selected,
              onPressed: () => context.go(address(d.id)),
            ),
        ],
      ),
    ],
  );
}

/// From the page of one device to the list.
class _Back extends StatelessWidget {
  const _Back({required this.to});
  final String to;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gaps.block),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      // the arrow, not the button around it, is in line with the page
      child: Transform.translate(
        offset: const Offset(-12, 0),
        child: Pressable(
          onPressed: () => context.go(to),
          padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              const Icon(Symbols.arrow_back_rounded),
              Text(L.of(context).back, style: AppText.label),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SearchField extends StatefulWidget {
  const _SearchField({super.key, required this.controller, required this.onChanged});
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  final _focus = FocusNode(debugLabel: 'search');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _clear() {
    widget.controller.clear();
    widget.onChanged();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final c = context.colors;
    return ListenableBuilder(
      listenable: _focus,
      builder: (context, child) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          shape: StadiumBorder(
            // 2 of its 3 px outside
            side: _focus.hasFocus ? BorderSide(color: c.primary, width: Pressable.ringWidth, strokeAlign: 1 / 3) : BorderSide.none,
          ),
        ),
        child: child,
      ),
      child: DecoratedBox(
        decoration: ShapeDecoration(color: c.surfaceContainer, shape: const StadiumBorder()),
        child: Row(
          children: [
            Expanded(
              // a node of its own, with its name also when it is filled
              child: Semantics(
                container: true,
                label: l.devSearch,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  onChanged: (_) => widget.onChanged(),
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  style: AppText.lead,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    hint: ExcludeSemantics(
                      child: Text(
                        l.devSearch,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.lead.copyWith(color: c.onSurfaceVariant),
                      ),
                    ),
                    hintFadeDuration: Duration.zero,
                    // 12 to the words: the field adds 4
                    prefixIcon: const Padding(
                      padding: EdgeInsetsDirectional.only(start: 20, end: 8),
                      child: Icon(Symbols.search_rounded, size: 24),
                    ),
                    prefixIconColor: c.onSurface,
                    prefixIconConstraints: const BoxConstraints(minHeight: 56),
                  ),
                ),
              ),
            ),
            if (widget.controller.text.isNotEmpty) IconAction(icon: Symbols.close_rounded, tooltip: l.clear, onPressed: _clear),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}
