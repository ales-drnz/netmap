// How far each direct device is: its usual latency, and the range around it.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/words.dart';
import '../../theme/theme.dart';
import '../../widgets/pressable.dart';
import '../../widgets/tone_block.dart';
import 'figures.dart';
import 'parts.dart';

class LatencySection extends StatelessWidget {
  const LatencySection({super.key, required this.rows, this.first = false});
  final List<LatencyRange> rows;
  final bool first;

  /// slower than the week before by at least this much: worth saying
  static const double worse = 1.1;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final colors = context.colors;
    final top = rows.map((r) => r.high).reduce(math.max) * 1.1;
    final ticks = axisTicks(top);
    double? trend(LatencyRange r) => switch (r.device.node.latency30?.trend) {
      final t? when t >= worse => t - 1,
      _ => null,
    };
    final columns = ChartColumns.devices(context, extra: rows.any((r) => trend(r) != null));
    // the rows reach 12 past their text, for the veil of hover and press
    final inset = WindowSize.of(context) == WindowSize.compact ? 4.0 : 12.0;
    const reach = 12.0;
    final mark = context.links.direct.mark;
    final range = Color.lerp(colors.surfaceContainer, mark, Theme.of(context).brightness == Brightness.light ? .35 : .4)!;
    return BoxSection(
      title: l.netLatencyBy,
      first: first,
      padding: EdgeInsets.fromLTRB(inset, 12, inset, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomPaint(
            painter: columns.stacked
                ? null
                : _Grid([for (final t in ticks) t / top], reach + columns.before, reach + columns.after, colors.surfaceContainerHigh),
            child: FocusRingLayer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final r in rows)
                    Pressable(
                      key: ValueKey(r.device.id),
                      corners: Corners.all(Corners.pressed),
                      align: null,
                      padding: const EdgeInsets.symmetric(horizontal: reach),
                      onPressed: () => context.go('/devices/${r.device.id}'),
                      label: [
                        r.device.name,
                        l.latencyMs(r.median.round()),
                        if (trend(r) case final t?) '+${l.pct(t, digits: 0)}',
                      ].join(', '),
                      child: ChartRow(
                        columns: columns,
                        minHeight: minTarget,
                        name: r.device.name,
                        track: SizedBox(
                          height: 20,
                          child: CustomPaint(painter: _Range(r.low / top, r.median / top, r.high / top, range, mark)),
                        ),
                        value: l.latencyMs(r.median.round()),
                        extra: trend(r) == null ? null : '+${l.pct(trend(r)!, digits: 0)}',
                      ),
                    ),
                ],
              ),
            ),
          ),
          ExcludeSemantics(
            child: Padding(
              padding: EdgeInsets.only(left: reach + columns.before, right: reach + columns.after),
              child: _Axis(ticks, top),
            ),
          ),
        ],
      ),
    );
  }
}

/// The marks of the axis, under the rows.
class _Axis extends StatelessWidget {
  const _Axis(this.ticks, this.top);
  final List<int> ticks;
  final double top;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final style = AppText.tiny.copyWith(color: context.dim);
    return LayoutBuilder(
      builder: (context, box) => Stack(
        clipBehavior: Clip.none,
        children: [
          for (final t in ticks)
            if (t == 0)
              Text('0', style: style)
            else
              Positioned(
                left: box.maxWidth * t / top,
                child: FractionalTranslation(
                  translation: const Offset(-.5, 0),
                  child: Text(l.number(t), style: style),
                ),
              ),
        ],
      ),
    );
  }
}

/// A line at each mark, behind the rows. Fractions of the track, which leaves
/// [before] and [after] at its sides.
class _Grid extends CustomPainter {
  _Grid(this.marks, this.before, this.after, this.color);
  final List<double> marks;
  final double before, after;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final track = size.width - before - after;
    for (final m in marks) {
      canvas.drawRect(Rect.fromLTWH((before + m * track).roundToDouble(), 0, 1, size.height), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_Grid o) => !listEquals(o.marks, marks) || o.before != before || o.after != after || o.color != color;
}

class _Range extends CustomPainter {
  _Range(this.low, this.median, this.high, this.range, this.mark);
  final double low, median, high;
  final Color range, mark;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    canvas.drawRRect(RRect.fromLTRBR(low * size.width, y - 4, high * size.width, y + 4, const Radius.circular(4)), Paint()..color = range);
    canvas.drawCircle(Offset(median * size.width, y), 7, Paint()..color = mark);
  }

  @override
  bool shouldRepaint(_Range o) => o.low != low || o.median != median || o.high != high || o.range != range || o.mark != mark;
}
