// How a device is connected, as a shape: polygon, colour and icon say the same
// thing, and the word is always next to it or in its semantics label.
import 'dart:math' as math;

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../data/model.dart';
import '../data/naming.dart';
import '../theme/theme.dart';

IconData statusIcon(DeviceStatus s) => switch (s) {
  DeviceStatus.direct => Symbols.bolt_rounded,
  DeviceStatus.online => Symbols.check_rounded,
  DeviceStatus.relay => Symbols.alt_route_rounded,
  DeviceStatus.oneWay => Symbols.east_rounded,
  DeviceStatus.offline => Symbols.power_settings_new_rounded,
  DeviceStatus.inactive => Symbols.bedtime_rounded,
};

IconData deviceIcon(DeviceType t) => switch (t) {
  DeviceType.pc => Symbols.desktop_windows_rounded,
  DeviceType.laptop => Symbols.laptop_chromebook_rounded,
  DeviceType.phone => Symbols.smartphone_rounded,
  DeviceType.tablet => Symbols.tablet_android_rounded,
  DeviceType.tv => Symbols.tv_rounded,
  DeviceType.server => Symbols.dns_rounded,
  DeviceType.console => Symbols.sports_esports_rounded,
  DeviceType.iot => Symbols.sensors_rounded,
};

class LinkShape extends StatelessWidget {
  const LinkShape({super.key, required this.status, required this.size, this.icon, this.you = false});

  /// a device's shape, with the icon of its type
  LinkShape.device(Device d, {super.key, required this.size, this.you = false}) : status = d.status, icon = deviceIcon(d.type);

  final DeviceStatus status;
  final double size;

  /// half the size; none in dots, legends and filters
  final IconData? icon;

  /// your own device: a ring of the same shape, drawn outside [size]
  final bool you;

  @override
  Widget build(BuildContext context) {
    final tone = context.links.of(status);
    final shape = MaterialShapeBorder(shape: statusPolygon(status));
    return ExcludeSemantics(
      child: SpringTo(
        value: (mark: tone.mark, on: tone.onMark),
        spring: Motion.defaultEffects,
        lerp: (a, b, t) => (mark: Color.lerp(a.mark, b.mark, t)!, on: Color.lerp(a.on, b.on, t)!),
        builder: (context, color, _) => SpringTo<ShapeBorder>(
          value: shape,
          spring: Motion.defaultSpatial,
          lerp: (a, b, t) => ShapeBorder.lerp(a, b, t)!,
          builder: (context, shape, _) => CustomPaint(
            painter: _ShapePainter(shape, color.mark, you ? context.colors.onSurface : null, dot: icon == null),
            child: SizedBox.square(
              dimension: size,
              child: icon == null
                  ? null
                  : Center(
                      child: Icon(icon, size: size / 2, fill: 1, color: color.on, applyTextScaling: false),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.shape, this.color, this.ring, {required this.dot});
  final ShapeBorder shape;
  final Color color;
  final Color? ring;
  final bool dot;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (ring != null) {
      // (a dot smaller than its 24 has a smaller ring too: see layoutWide)
      final small = math.min(1.0, size.width / 24);
      final (outside, gap) = dot ? (5 * small, 3 * small) : (size.width * .12, size.width * .06);
      canvas.drawPath(
        Path.combine(PathOperation.difference, shape.getOuterPath(rect.inflate(outside)), shape.getOuterPath(rect.inflate(gap))),
        Paint()..color = ring!,
      );
    }
    canvas.drawPath(shape.getOuterPath(rect), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ShapePainter o) => o.shape != shape || o.color != color || o.ring != ring || o.dot != dot;
}
