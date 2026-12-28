// Which part of the map a wide window shows: all of it, until the viewer
// moves it. The bar that zooms, and the legend that takes the place of the
// heads of the lanes once they may be out of sight.
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../data/live.dart';
import '../l10n/app_localizations.dart';
import '../l10n/words.dart';
import '../theme/theme.dart';
import '../widgets/icon_action.dart';
import '../widgets/link_shape.dart';
import '../widgets/tone_block.dart';

/// Where the map is drawn: its top left corner in the window, and its scale.
typedef MapPlace = ({Offset at, double scale});

class MapViewport extends ChangeNotifier {
  static const double minScale = .3;
  static const double maxScale = 3;

  /// the window's part left free for the map
  Rect _area = Rect.zero;
  MapPlace _home = (at: Offset.zero, scale: 1);
  MapPlace? _moved;

  MapPlace get place => _moved ?? _home;

  /// the viewer has moved it
  bool get moved => _moved != null;
  bool get canZoomIn => place.scale < maxScale;
  bool get canZoomOut => place.scale > minScale;

  /// The place where the whole map shows; called while the map is laid out.
  void settle(Rect area, MapPlace home) {
    _area = area;
    _home = home;
  }

  void _set(MapPlace? place) {
    if (place == _moved) return;
    _moved = place;
    notifyListeners();
  }

  void showAll() => _set(null);

  void panBy(Offset delta) {
    if (delta != Offset.zero) _set((at: place.at + delta, scale: place.scale));
  }

  /// [focus] stays where it is; the middle of the free part by default
  void zoomBy(double factor, {Offset? focus}) {
    final (:at, :scale) = place;
    final to = (scale * factor).clamp(minScale, maxScale);
    if (to == scale) return;
    final still = focus ?? _area.center;
    _set((at: still - (still - at) * (to / scale), scale: to));
  }

  /// Brings [rect], a part of the map, into the free part of the window.
  void reveal(Rect rect) {
    final (:at, :scale) = place;
    final now = (rect.topLeft * scale + at) & (rect.size * scale);
    double shift(double from, double to, double least, double most) => from < least
        ? least - from
        : to > most
        ? math.max(least - from, most - to)
        : 0;
    if (moved) panBy(Offset(shift(now.left, now.right, _area.left, _area.right), shift(now.top, now.bottom, _area.top, _area.bottom)));
  }
}

class ZoomBar extends StatelessWidget {
  const ZoomBar({super.key, required this.viewport});
  final MapViewport viewport;

  static const double _step = 1.3;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return ToneBlock(
      color: context.colors.surfaceContainerHigh,
      corners: Corners.all(toolbarHeight / 2),
      padding: const EdgeInsets.all(8),
      child: ListenableBuilder(
        listenable: viewport,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            IconAction(
              icon: Symbols.remove_rounded,
              tooltip: l.zoomOut,
              onPressed: viewport.canZoomOut ? () => viewport.zoomBy(1 / _step) : null,
              focusableWhenDisabled: true,
            ),
            IconAction(
              icon: Symbols.add_rounded,
              tooltip: l.zoomIn,
              onPressed: viewport.canZoomIn ? () => viewport.zoomBy(_step) : null,
              focusableWhenDisabled: true,
            ),
            IconAction(icon: Symbols.fit_screen_rounded, tooltip: l.zoomFit, onPressed: viewport.showAll),
          ],
        ),
      ),
    );
  }
}

/// How many devices are in each state, only while the map is moved.
class Legend extends ConsumerWidget {
  const Legend({super.key, required this.viewport});
  final MapViewport viewport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref.watch(networkProvider.select((n) => n?.counts));
    final l = L.of(context);
    return ListenableBuilder(
      listenable: viewport,
      builder: (context, bar) => viewport.moved && counts != null && counts.total > 0 ? bar! : const SizedBox.shrink(),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: l.legend,
        child: ToneBlock(
          color: context.colors.surfaceContainerHigh,
          corners: Corners.all(toolbarHeight / 2),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: toolbarHeight - 24),
            child: Align(
              widthFactor: 1,
              heightFactor: 1,
              child: Wrap(
                spacing: 20,
                runSpacing: 8,
                children: [
                  for (final s in counts?.present ?? const Iterable.empty())
                    Semantics(
                      container: true,
                      label: '${l.status(s)}: ${counts!.of(s)}',
                      excludeSemantics: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 8,
                        children: [
                          LinkShape(status: s, size: 16),
                          Text('${counts.of(s)}', style: AppText.label),
                          Text(l.status(s), style: AppText.body.copyWith(color: context.colors.onSurfaceVariant)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
