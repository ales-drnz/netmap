// The lines from the hub to the lanes, the only thing on the map that is
// painted and not a widget. A dashed line = the data is old.
import 'package:material_ui/material_ui.dart';

import '../data/model.dart';
import '../theme/theme.dart';
import 'lanes.dart';

class Connectors extends CustomPainter {
  Connectors({required this.layout, required this.colors, required this.dashed});
  final MapLayout layout;
  final LinkColors colors;
  final bool dashed;

  static const double _width = 4;
  static const double _dash = 2;
  static const double _gap = 10;

  static Path _line(LaneBox lane, {required bool wide}) {
    final a = lane.start, b = lane.end;
    if (wide) {
      final middle = (a.dx + b.dx) / 2;
      return Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(middle + 2, a.dy, middle, b.dy, b.dx, b.dy);
    }
    // straight down, then round into the lane
    return Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(a.dx, b.dy - 16)
      ..quadraticBezierTo(a.dx, b.dy, b.dx, b.dy);
  }

  static Path _dashes(Path line) {
    final out = Path();
    for (final m in line.computeMetrics()) {
      for (var at = 0.0; at < m.length; at += _dash + _gap) {
        out.addPath(m.extractPath(at, at + _dash), Offset.zero);
      }
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round;
    // the longest first: under the hub each colour shows down to its own bend
    for (final lane in layout.lanes.reversed) {
      final status = lane.lane.status;
      final line = _line(lane, wide: layout.wide);
      paint.color = colors.of(status == DeviceStatus.inactive ? DeviceStatus.offline : status).mark;
      canvas.drawPath(dashed ? _dashes(line) : line, paint);
    }
  }

  @override
  bool shouldRepaint(Connectors old) => old.layout != layout || old.colors != colors || old.dashed != dashed;
}
