// A device opens: its shape travels from where it was pressed (the map, a row)
// to the header of the device.
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// Where a device's shape starts from. Call it as the device is pressed, with
/// the context of the shape itself.
void departShape(BuildContext shape, String deviceId) {
  final box = shape.findRenderObject();
  if (box is RenderBox && box.hasSize) _last = (id: deviceId, from: box.localToGlobal(Offset.zero) & box.size, at: DateTime.now());
}

({String id, Rect from, DateTime at})? _last;

/// Takes the departure of [id], if it has just happened.
Rect? _take(String id) {
  final last = _last;
  _last = null;
  final fresh = last != null && last.id == id && DateTime.now().difference(last.at) < const Duration(milliseconds: 500);
  return fresh ? last.from : null;
}

/// The shape in the header: if its device was just pressed, it comes from
/// there, above everything; otherwise it is simply there.
class ArrivingShape extends StatefulWidget {
  const ArrivingShape({super.key, required this.deviceId, required this.child});
  final String deviceId;

  /// drawn to scale while it travels
  final Widget child;

  @override
  State<ArrivingShape> createState() => _ArrivingShapeState();
}

class _ArrivingShapeState extends State<ArrivingShape> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController.unbounded(vsync: this, value: 1);
  final _overlay = OverlayPortalController();
  final _place = GlobalKey();
  Rect? _from;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = Motion.reduced(context);
    if (!_started) {
      _started = true;
      final from = _take(widget.deviceId);
      if (from != null && !reduced) {
        _from = from;
        _overlay.show();
        runSpring(_t, Motion.defaultSpatial).whenComplete(_land);
      }
    } else if (reduced && _from != null) {
      _t.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _land());
    }
  }

  void _land() {
    if (!mounted || _from == null) return;
    setState(() => _from = null);
    _overlay.hide();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  Rect _rect(BuildContext overlay) {
    final origin = overlay.findAncestorRenderObjectOfType<RenderBox>();
    Rect local(Rect r) => origin == null || !origin.hasSize ? r : origin.globalToLocal(r.topLeft) & r.size;
    final from = local(_from!);
    final box = _place.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return from;
    return Rect.lerp(from, local(box.localToGlobal(Offset.zero) & box.size), _t.value)!;
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _overlay,
    overlayChildBuilder: (context) => AnimatedBuilder(
      animation: _t,
      builder: (context, child) => _from == null ? const SizedBox.shrink() : Positioned.fromRect(rect: _rect(context), child: child!),
      child: IgnorePointer(child: FittedBox(child: widget.child)),
    ),
    child: Visibility(
      key: _place,
      visible: _from == null,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: widget.child,
    ),
  );
}
