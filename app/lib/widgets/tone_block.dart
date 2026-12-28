// A flat block of one tone. Text and icons inside it take its content colour.
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class ToneBlock extends StatelessWidget {
  const ToneBlock({super.key, this.color, this.foreground, this.dim, this.corners, this.padding = EdgeInsets.zero, required this.child});

  /// surfaceContainer by default
  final Color? color;

  /// text and icons; onSurface by default
  final Color? foreground;

  /// secondary text ([ToneShortcuts.dim]); by default onSurfaceVariant on a
  /// plain block, and [foreground] on a coloured one
  final Color? dim;

  /// [Corners.block] by default
  final BorderRadius? corners;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: color ?? context.colors.surfaceContainer, borderRadius: corners ?? Corners.all(Corners.block)),
    child: Padding(
      padding: padding,
      child: ToneInk(foreground: foreground, dim: dim, child: child),
    ),
  );
}

/// The colours of text and icons under it.
class ToneInk extends StatelessWidget {
  const ToneInk({super.key, this.foreground, this.dim, required this.child});
  final Color? foreground;
  final Color? dim;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final fg = foreground ?? context.colors.onSurface;
    return _Dim(
      color: dim ?? foreground ?? context.colors.onSurfaceVariant,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: fg),
        child: IconTheme.merge(
          data: IconThemeData(color: fg),
          child: child,
        ),
      ),
    );
  }
}

class _Dim extends InheritedWidget {
  const _Dim({required this.color, required super.child});
  final Color color;

  @override
  bool updateShouldNotify(_Dim old) => old.color != color;
}

extension ToneShortcuts on BuildContext {
  /// secondary text on the block this is in
  Color get dim => dependOnInheritedWidgetOfExactType<_Dim>()?.color ?? colors.onSurfaceVariant;
}
