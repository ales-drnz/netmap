// A list of rows: 2 px between them, large corners only at its two ends. The
// one look of every list in the app.
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'pressable.dart';
import 'tone_block.dart';

/// Rows of [Segment]s, or of the widgets built on it (DeviceRow, FactRow,
/// EventRow).
class SegmentedList extends StatelessWidget {
  const SegmentedList({super.key, required this.children, this.color});
  final List<Widget> children;

  /// of the rows; surfaceContainer by default
  final Color? color;

  @override
  Widget build(BuildContext context) => FocusRingLayer(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: Gaps.segment,
      children: [
        for (final (i, child) in children.indexed)
          _Place(
            key: child.key,
            corners: segmentCorners(i, children.length),
            color: color ?? context.colors.surfaceContainer,
            child: child,
          ),
      ],
    ),
  );
}

class _Place extends InheritedWidget {
  const _Place({super.key, required this.corners, required this.color, required super.child});
  final BorderRadius corners;
  final Color color;

  @override
  bool updateShouldNotify(_Place old) => old.corners != corners || old.color != color;
}

/// One row. With [onPressed] it can be pressed as a whole.
class Segment extends StatelessWidget {
  const Segment({
    super.key,
    required this.child,
    this.onPressed,
    this.selected = false,
    this.color,
    this.foreground,
    this.label,
    this.tooltip,
    this.link = false,
    this.minHeight = 56,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  });
  final Widget child;
  final VoidCallback? onPressed;

  /// the one that is open beside the list
  final bool selected;

  /// instead of the list's colour, with its [foreground]
  final Color? color;
  final Color? foreground;

  /// see [Pressable.label]
  final String? label;
  final String? tooltip;
  final bool link;
  final double minHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final place = context.dependOnInheritedWidgetOfExactType<_Place>();
    final c = context.colors;
    final corners = place?.corners ?? Corners.all(Corners.list);
    final fill = color ?? place?.color ?? c.surfaceContainer;
    if (onPressed == null) {
      // read out one row at a time
      return Semantics(
        container: true,
        child: DecoratedBox(
          decoration: BoxDecoration(color: fill, borderRadius: corners),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: padding,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                heightFactor: 1,
                // on a coloured list the text around it already has its colour
                child: foreground == null ? child : ToneInk(foreground: foreground, child: child),
              ),
            ),
          ),
        ),
      );
    }
    return Pressable(
      onPressed: onPressed,
      color: selected ? c.secondaryContainer : fill,
      foreground: selected ? c.onSecondaryContainer : foreground,
      corners: selected ? Corners.all(Corners.chosen) : corners,
      hoverCorners: selected ? null : Corners.all(Corners.list),
      selected: selected ? true : null,
      label: label,
      tooltip: tooltip,
      link: link,
      minSize: Size(0, minHeight),
      padding: padding,
      align: AlignmentDirectional.centerStart,
      child: child,
    );
  }
}
