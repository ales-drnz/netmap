// Motion: four springs, each started by a touch or by a change of data. At
// rest nothing schedules a frame, and nothing moves at the first draw. With
// reduced motion every change takes its final value at once.
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

abstract final class Motion {
  /// corners: press, hover, choice
  static const fastSpatial = Springs.expressiveFastSpatial;

  /// a device opens or changes lane, a pane comes in
  static const defaultSpatial = Springs.expressiveDefaultSpatial;

  /// the layer of hover and press
  static const fastEffects = Springs.expressiveFastEffects;

  /// colours and fades
  static const defaultEffects = Springs.expressiveDefaultEffects;

  static bool reduced(BuildContext context) => MediaQuery.disableAnimationsOf(context);
}

/// Follows [value]: when it changes, [builder] is given the way from the value
/// on screen to the new one, on [spring].
///
/// [lerp] receives a little more than 1 when the spring overshoots; the springs
/// for colour and opacity never do.
class SpringTo<T> extends StatefulWidget {
  const SpringTo({super.key, required this.value, required this.spring, required this.lerp, required this.builder, this.child});
  final T value;
  final SpringDescription spring;
  final T Function(T from, T to, double t) lerp;
  final Widget Function(BuildContext context, T value, Widget? child) builder;
  final Widget? child;

  @override
  State<SpringTo<T>> createState() => _SpringToState<T>();
}

class _SpringToState<T> extends State<SpringTo<T>> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController.unbounded(vsync: this, value: 1);
  late T _from = widget.value;

  T get _now => _t.value == 1 ? widget.value : widget.lerp(_from, widget.value, _t.value);

  @override
  void didUpdateWidget(SpringTo<T> old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    _from = _t.value == 1 ? old.value : old.lerp(_from, old.value, _t.value);
    if (Motion.reduced(context)) {
      _t.value = 1;
    } else {
      runSpring(_t, widget.spring);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // reduced motion was turned on while something moved
    if (Motion.reduced(context) && _t.isAnimating) _t.value = 1;
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: _t, builder: (context, child) => widget.builder(context, _now, child), child: widget.child);
}

/// Runs [controller] from 0 to exactly 1 on [spring].
TickerFuture runSpring(AnimationController controller, SpringDescription spring) =>
    controller.animateWith(SpringSimulation(spring, 0, 1, 0, snapToEnd: true, tolerance: const Tolerance(distance: .002, velocity: .02)));

/// Tells the widgets under it whether the first draw is over: what is there
/// from the start does not come in.
class FirstDraw extends StatefulWidget {
  const FirstDraw({super.key, required this.child});
  final Widget child;

  /// without a [FirstDraw] above, it is over
  static bool isOver(BuildContext context) => context.getInheritedWidgetOfExactType<_FirstDraw>()?.state._over ?? true;

  @override
  State<FirstDraw> createState() => _FirstDrawState();
}

class _FirstDrawState extends State<FirstDraw> {
  bool _over = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _over = true);
  }

  @override
  Widget build(BuildContext context) => _FirstDraw(state: this, child: widget.child);
}

class _FirstDraw extends InheritedWidget {
  const _FirstDraw({required this.state, required super.child});
  final _FirstDrawState state;

  @override
  bool updateShouldNotify(_FirstDraw old) => false;
}

/// A new pane or menu: it comes up 16 px and fades in, once, when it is
/// mounted. Give it a key to play it again for other content.
class Arrive extends StatefulWidget {
  const Arrive({super.key, required this.child});
  final Widget child;

  static const double distance = 16;

  @override
  State<Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<Arrive> with TickerProviderStateMixin {
  late final AnimationController _move = AnimationController.unbounded(vsync: this, value: 1);
  late final AnimationController _fade = AnimationController.unbounded(vsync: this, value: 1);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _move.value = _fade.value = 1;
    } else if (!_started && FirstDraw.isOver(context)) {
      runSpring(_move, Motion.defaultSpatial);
      runSpring(_fade, Motion.defaultEffects);
    }
    _started = true;
  }

  @override
  void dispose() {
    _move.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_move, _fade]),
    builder: (context, child) => Opacity(
      opacity: _fade.value.clamp(0, 1),
      child: Transform.translate(offset: Offset(0, Arrive.distance * (1 - _move.value)), child: child),
    ),
    child: widget.child,
  );
}
