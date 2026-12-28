// One choice of a few, side by side: the parts touch, the chosen one is a pill.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'pressable.dart';

class ConnectedGroup<T> extends StatelessWidget {
  const ConnectedGroup({super.key, required this.items, required this.value, required this.onChanged, this.label, this.color});
  final List<(T value, String text)> items;
  final T value;
  final ValueChanged<T> onChanged;

  /// what is being chosen, for screen readers
  final String? label;

  /// of the parts that are not chosen; surfaceContainer by default
  final Color? color;

  static const double _end = 24;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: label,
    child: FocusRingLayer(
      child: LayoutBuilder(
        builder: (context, box) {
          final padding = WindowSize.of(context) == WindowSize.compact ? 8.0 : 12.0;
          final widths = [for (final (_, text) in items) _natural(context, text) + 2 * padding];
          final free = box.maxWidth - widths.fold(0.0, (a, b) => a + b) - Gaps.segment * (items.length - 1);
          // it does not fit (large text): one above the other
          if (free < 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: Gaps.segment,
              children: [for (var i = 0; i < items.length; i++) _part(context, i, Axis.vertical, padding)],
            );
          }
          return Row(
            spacing: Gaps.segment,
            children: [
              for (var i = 0; i < items.length; i++)
                SizedBox(width: widths[i] + free / items.length, child: _part(context, i, Axis.horizontal, padding)),
            ],
          );
        },
      ),
    ),
  );

  double _natural(BuildContext context, String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: AppText.choice),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return math.max(width.ceilToDouble() + 1, 32);
  }

  Widget _part(BuildContext context, int i, Axis axis, double padding) {
    final (value, text) = items[i];
    final on = value == this.value;
    final c = context.colors;
    return Pressable(
      onPressed: () => onChanged(value),
      selected: on,
      color: on ? c.primary : color ?? c.surfaceContainer,
      foreground: on ? c.onPrimary : null,
      corners: on ? Corners.all(_end) : segmentCorners(i, items.length, axis: axis, outer: _end, inner: Corners.group),
      pressedCorners: Corners.all(on ? _end : Corners.inner),
      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 4),
      child: Text(text, textAlign: TextAlign.center, style: AppText.choice),
    );
  }
}
