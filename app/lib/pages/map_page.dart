// Home: how you are connected and the services, beside the map or over it. A
// device opened on the map takes the place of the first two.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/live.dart';
import '../l10n/app_localizations.dart';
import '../map/home_blocks.dart';
import '../map/map_state.dart';
import '../map/map_view.dart';
import '../map/viewport.dart';
import '../theme/theme.dart';
import '../widgets/banner.dart';
import '../widgets/page_frame.dart';
import '../widgets/page_loading.dart';
import 'device_detail.dart';

class MapPage extends ConsumerWidget {
  const MapPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = L.of(context).navMap;
    if (ref.watch(networkProvider.select((n) => n == null))) return PageLoading(title: title);
    if (WindowSize.of(context) == WindowSize.expanded) {
      return Title(title: '$title · Netmap', color: context.colors.primary, child: const _WideMap());
    }
    return PageFrame(route: '/', title: title, showTitle: false, pane: const [HomeBlocks()], content: const [NarrowMap()]);
  }
}

class _WideMap extends ConsumerStatefulWidget {
  const _WideMap();

  @override
  ConsumerState<_WideMap> createState() => _WideMapState();
}

class _WideMapState extends ConsumerState<_WideMap> {
  final _viewport = MapViewport();
  final _map = GlobalKey<MapViewState>();
  final _pane = FocusNode(debugLabel: 'pane', canRequestFocus: false, skipTraversal: true);

  @override
  void dispose() {
    _viewport.dispose();
    _pane.dispose();
    super.dispose();
  }

  void _close() => _map.currentState?.close(refocus: _pane.hasFocus);

  /// Escape closes the open device, from the map and from the pane
  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.escape || ref.read(openDeviceProvider) == null) {
      return KeyEventResult.ignored;
    }
    _close();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final g = PageGeometry.of(context);
    final top = g.top + MediaQuery.paddingOf(context).top;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: Stack(
        children: [
          Positioned.fill(
            child: MapView(key: _map, viewport: _viewport),
          ),
          Positioned(
            left: g.edge - _Pane.ring,
            top: top - _Pane.ring,
            bottom: Gaps.pane + toolbarHeight + Gaps.pane - _Pane.ring,
            width: g.pane + 2 * _Pane.ring,
            child: Align(
              alignment: Alignment.topCenter,
              child: Focus(
                focusNode: _pane,
                child: _Pane(onClose: _close),
              ),
            ),
          ),
          Positioned(
            left: g.edge,
            bottom: Gaps.pane,
            child: ZoomBar(viewport: _viewport),
          ),
          Positioned(
            left: g.contentStart,
            right: g.edge,
            bottom: Gaps.pane,
            child: Align(
              alignment: Alignment.bottomRight,
              heightFactor: 1,
              child: Legend(viewport: _viewport),
            ),
          ),
        ],
      ),
    );
  }
}

/// On the left, over the map and as tall as what is in it: you and the
/// services, or the open device.
class _Pane extends ConsumerWidget {
  const _Pane({required this.onClose});
  final VoidCallback onClose;

  /// room for the focus ring outside the blocks
  static const double ring = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(openDeviceProvider);
    // (a device can leave the network while it is open)
    final open = ref.watch(networkProvider.select((n) => picked != null && n?.byId(picked) != null)) ? picked : null;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(Corners.block + ring), bottom: Radius.circular(Corners.list + ring)),
      child: ColoredBox(
        color: context.colors.surface,
        child: Arrive(
          key: ValueKey(open),
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.all(ring),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (ProblemBanner.shown(ref))
                    const Padding(
                      padding: EdgeInsets.only(bottom: Gaps.block),
                      child: ProblemBanner(),
                    ),
                  if (open == null) const HomeBlocks() else DeviceDetail(id: open, onClose: onClose),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
