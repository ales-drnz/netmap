// Everything that can be touched: one surface with the same states
// everywhere. Hover and press lay a veil of the content's colour, a press also
// changes the corners, the keyboard's focus draws a ring outside.
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'tone_block.dart';

class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onPressed,
    required this.child,
    this.color = const Color(0x00000000),
    this.foreground,
    this.dim,
    this.corners = const BorderRadius.all(Radius.circular(Corners.full)),
    this.hoverCorners,
    this.pressedCorners,
    this.padding = EdgeInsets.zero,
    this.minSize = const Size(minTarget, minTarget),
    this.align = Alignment.center,
    this.label,
    this.tooltip,
    this.selected,
    this.link = false,
    this.expanded,
    this.ringColor,
    this.ringOffset = 2,
    this.focusNode,
    this.focusableWhenDisabled = false,
  });

  /// null = disabled
  final VoidCallback? onPressed;
  final Widget child;
  final Color color;

  /// text and icons, and the veil; onSurface by default
  final Color? foreground;

  /// see [ToneBlock.dim]
  final Color? dim;
  final BorderRadius corners;

  /// [corners] by default
  final BorderRadius? hoverCorners;

  /// [hoverCorners], or [corners], by default
  final BorderRadius? pressedCorners;
  final EdgeInsetsGeometry padding;
  final Size minSize;

  /// null: the child is given the whole width and height
  final AlignmentGeometry? align;

  /// what a screen reader says; null = the text inside
  final String? label;
  final String? tooltip;

  /// one choice of a few: whether this is the current one
  final bool? selected;

  /// it leads out of the app
  final bool link;

  /// it opens something: whether that is open
  final bool? expanded;

  /// primary by default
  final Color? ringColor;

  /// from the edge to the ring, outwards; negative = inside
  final double ringOffset;
  final FocusNode? focusNode;

  /// a control that is disabled for a while (zoom at its limit) keeps the focus
  final bool focusableWhenDisabled;

  static const double hoverVeil = .08;
  static const double pressVeil = .12;
  static const double disabledOpacity = .38;
  static const double ringWidth = 3;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hover = false, _down = false, _focus = false, _ring = false;
  _RingLayerState? _layer;

  bool get _enabled => widget.onPressed != null;

  void _press() {
    if (mounted) widget.onPressed?.call();
  }

  late final _actions = <Type, Action<Intent>>{
    ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _press()),
    ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) => _press()),
  };

  BorderRadius get _corners => _down && _enabled
      ? widget.pressedCorners ?? widget.hoverCorners ?? widget.corners
      : _hover && _enabled
      ? widget.hoverCorners ?? widget.corners
      : widget.corners;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final layer = context.dependOnInheritedWidgetOfExactType<_RingLayer>()?.state;
    if (layer != _layer) {
      _layer?._clear(this);
      _layer = layer;
    }
  }

  @override
  void didUpdateWidget(Pressable old) {
    super.didUpdateWidget(old);
    if (!_enabled) _down = false;
  }

  @override
  void dispose() {
    _layer?._clear(this);
    super.dispose();
  }

  BorderRadius _lerpCorners(BorderRadius a, BorderRadius b, double t) {
    // a pill's radius is "as much as it takes": here, half of the least height
    final most = widget.minSize.height / 2;
    Radius r(Radius a, Radius b) {
      final from = a.x > most ? most : a.x, to = b.x > most ? most : b.x;
      final x = from + (to - from) * t;
      return Radius.circular(x < 0 ? 0 : x);
    }

    return BorderRadius.only(
      topLeft: r(a.topLeft, b.topLeft),
      topRight: r(a.topRight, b.topRight),
      bottomLeft: r(a.bottomLeft, b.bottomLeft),
      bottomRight: r(a.bottomRight, b.bottomRight),
    );
  }

  @override
  Widget build(BuildContext context) {
    final foreground = widget.foreground ?? context.colors.onSurface;
    final ring = _Ring(this, _corners, widget.ringColor ?? context.colors.primary, widget.ringOffset);
    if (_layer != null) _ring ? _layer!._show(ring) : _layer!._clear(this);

    Widget content = Padding(padding: widget.padding, child: widget.child);
    if (widget.align != null) content = Align(alignment: widget.align!, widthFactor: 1, heightFactor: 1, child: content);
    content = ConstrainedBox(
      constraints: BoxConstraints(minWidth: widget.minSize.width, minHeight: widget.minSize.height),
      child: content,
    );

    Widget out = SpringTo(
      value: (color: widget.color, ink: foreground, dim: widget.dim ?? widget.foreground ?? context.colors.onSurfaceVariant),
      spring: Motion.defaultEffects,
      lerp: (a, b, t) => (color: Color.lerp(a.color, b.color, t)!, ink: Color.lerp(a.ink, b.ink, t)!, dim: Color.lerp(a.dim, b.dim, t)!),
      child: content,
      builder: (context, tone, child) => SpringTo(
        value: _corners,
        spring: Motion.fastSpatial,
        lerp: _lerpCorners,
        child: ToneInk(foreground: tone.ink, dim: tone.dim, child: child!),
        builder: (context, corners, child) => SpringTo(
          value: !_enabled
              ? 0.0
              : _down
              ? Pressable.pressVeil
              : _hover
              ? Pressable.hoverVeil
              : 0.0,
          spring: Motion.fastEffects,
          lerp: (a, b, t) => a + (b - a) * t,
          child: child,
          builder: (context, veil, child) => CustomPaint(
            painter: _Surface(tone.color, tone.ink, veil, corners),
            foregroundPainter: _ring && _layer == null ? _RingPainter(ring) : null,
            child: child,
          ),
        ),
      ),
    );
    if (!_enabled) out = Opacity(opacity: Pressable.disabledOpacity, child: out);

    out = Semantics(
      container: true,
      button: !widget.link,
      link: widget.link,
      enabled: _enabled,
      selected: widget.selected,
      expanded: widget.expanded,
      label: widget.label,
      focusable: _enabled || widget.focusableWhenDisabled,
      focused: _focus,
      onTap: widget.onPressed,
      excludeSemantics: widget.label != null,
      child: FocusableActionDetector(
        enabled: _enabled || widget.focusableWhenDisabled,
        focusNode: widget.focusNode,
        includeFocusSemantics: false,
        actions: _enabled ? _actions : null,
        onShowFocusHighlight: (v) => setState(() => _ring = v),
        onFocusChange: (v) => setState(() => _focus = v),
        // (the detector's own hover is off after any touch, also for a mouse)
        child: MouseRegion(
          cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: widget.onPressed,
            onTapDown: _enabled ? (_) => setState(() => _down = true) : null,
            onTapUp: _enabled ? (_) => setState(() => _down = false) : null,
            onTapCancel: _enabled ? () => setState(() => _down = false) : null,
            child: out,
          ),
        ),
      ),
    );
    if (widget.tooltip != null) out = Tooltip(message: widget.tooltip, excludeFromSemantics: true, child: out);
    return out;
  }
}

class _Surface extends CustomPainter {
  _Surface(this.color, this.ink, this.veil, this.corners);
  final Color color, ink;
  final double veil;
  final BorderRadius corners;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Color.alphaBlend(ink.withValues(alpha: ink.a * veil.clamp(0, 1)), color);
    if (fill.a == 0) return;
    canvas.drawRRect(corners.toRRect(Offset.zero & size).scaleRadii(), Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_Surface o) => o.color != color || o.ink != ink || o.veil != veil || o.corners != corners;
}

/// The ring of the control with the keyboard's focus.
@immutable
class _Ring {
  const _Ring(this.owner, this.corners, this.color, this.offset);
  final _PressableState owner;
  final BorderRadius corners;
  final Color color;
  final double offset;

  void paint(Canvas canvas, Rect rect) {
    final base = corners.toRRect(rect).scaleRadii();
    canvas.drawRRect(
      base.inflate(offset + Pressable.ringWidth / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = Pressable.ringWidth
        ..color = color,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _Ring && other.owner == owner && other.corners == corners && other.color == color && other.offset == offset;

  @override
  int get hashCode => Object.hash(owner, corners, color, offset);
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.ring);
  final _Ring ring;

  @override
  void paint(Canvas canvas, Size size) => ring.paint(canvas, Offset.zero & size);

  @override
  bool shouldRepaint(_RingPainter o) => o.ring != ring;
}

/// Draws the focus ring of the controls under it over all of them: where they
/// stand 2 px apart, the next one would cover it. Not for content that scrolls
/// inside it.
class FocusRingLayer extends StatefulWidget {
  const FocusRingLayer({super.key, required this.child});
  final Widget child;

  @override
  State<FocusRingLayer> createState() => _RingLayerState();
}

class _RingLayerState extends State<FocusRingLayer> {
  final _ring = ValueNotifier<_Ring?>(null);

  // called while the controls build: the painter hears of it after the frame's
  // layout, in the same frame
  void _show(_Ring ring) {
    if (_ring.value != ring) _set(ring);
  }

  void _clear(_PressableState owner) {
    if (_ring.value?.owner == owner) _set(null);
  }

  void _set(_Ring? ring) {
    if (mounted) _ring.value = ring;
  }

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _RingLayer(
    state: this,
    child: CustomPaint(foregroundPainter: _LayerPainter(_ring, () => context.findRenderObject()), child: widget.child),
  );
}

class _RingLayer extends InheritedWidget {
  const _RingLayer({required this.state, required super.child});
  final _RingLayerState state;

  @override
  bool updateShouldNotify(_RingLayer old) => old.state != state;
}

class _LayerPainter extends CustomPainter {
  _LayerPainter(this.ring, this.layer) : super(repaint: ring);
  final ValueNotifier<_Ring?> ring;
  final RenderObject? Function() layer;

  @override
  void paint(Canvas canvas, Size size) {
    final r = ring.value;
    if (r == null || !r.owner.mounted) return;
    final box = r.owner.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    r.paint(canvas, MatrixUtils.transformRect(box.getTransformTo(layer()), Offset.zero & box.size));
  }

  @override
  bool shouldRepaint(_LayerPainter o) => o.ring != ring;
}
