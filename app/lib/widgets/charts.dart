// Small charts, drawn by hand: no charting library to download or bundle.
// Each one has a spoken summary (Semantics label), and empty slots stay empty:
// the page never draws data it does not have.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../data/stats.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart';
import 'tone_block.dart';

/// The last 24 hours in 60 cells of 24 minutes, oldest first: the darker the
/// cell, the more the device was online; a full grey cell = offline the whole
/// slot; a low tick = no data. With [ends], "24 h ago" and "now" underneath.
class AvailabilityStrip extends StatelessWidget {
  const AvailabilityStrip({super.key, required this.beats, this.height = 40, required this.semanticLabel, this.ends = true});
  final List<double?> beats;
  final double height;
  final String semanticLabel;
  final bool ends;

  @override
  Widget build(BuildContext context) {
    final strip = Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _Strip(beats, [for (var s = -1; s <= 5; s++) _stepColor(context, s)])),
      ),
    );
    if (!ends) return strip;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [strip, const SizedBox(height: 4), const AvailabilityEnds()]);
  }
}

/// "24 h ago" … "now", under an [AvailabilityStrip].
class AvailabilityEnds extends StatelessWidget {
  const AvailabilityEnds({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final style = AppText.tiny.copyWith(color: context.dim);
    return ExcludeSemantics(
      child: Row(
        children: [
          Expanded(child: Text(l.availAgo24, style: style)),
          Text(l.availNow, style: style),
        ],
      ),
    );
  }
}

class _Strip extends CustomPainter {
  _Strip(this.beats, this.steps);
  final List<double?> beats;

  /// colours of the steps -1..5
  final List<Color> steps;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 60;
    // a narrow strip has no room for the gaps
    final gap = size.width < 240 ? 0.0 : 1.0;
    final w = (size.width - gap * (n - 1)) / n;
    for (var i = 0; i < n; i++) {
      final step = seqStep(i < beats.length ? beats[i] : null);
      final x = i * (w + gap);
      // no data: a low tick on the baseline
      final r = step == -1 ? Rect.fromLTWH(x, size.height - 4, w, 4) : Rect.fromLTWH(x, 0, w, size.height);
      final paint = Paint()
        ..color = steps[step + 1]
        // cells that touch: soft edges would show a line between two of them
        ..isAntiAlias = gap > 0;
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(gap == 0 ? 0 : 2)), paint);
    }
  }

  @override
  bool shouldRepaint(_Strip o) => o.beats != beats || !listEquals(o.steps, steps);
}

/// Latency samples as a line (gaps where there was no direct latency), with
/// the median and, if known, the previous week's median as dashed lines that
/// are named in the key below.
class LatencyLine extends StatelessWidget {
  const LatencyLine({super.key, required this.samples, this.median, this.previous, this.height = 112, required this.semanticLabel});
  final List<double?> samples;
  final double? median;
  final double? previous;
  final double height;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final medianColor = context.colors.onSurfaceVariant, previousColor = context.links.relay.mark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: semanticLabel,
          child: SizedBox(
            height: height,
            child: CustomPaint(painter: _Line(samples, [(previous, previousColor), (median, medianColor)], context.colors.primary)),
          ),
        ),
        ChartKey(
          items: [
            if (median != null) (color: medianColor, text: l.chartMedian(median!.round()), dashed: true),
            if (previous != null) (color: previousColor, text: l.chartPrevWeek(previous!.round()), dashed: true),
          ],
        ),
      ],
    );
  }
}

class _Line extends CustomPainter {
  _Line(this.samples, this.refs, this.color);
  final List<double?> samples;
  final List<(double?, Color)> refs;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final values = samples.whereType<double>();
    if (values.isEmpty) return;
    final top = [...values, for (final (v, _) in refs) ?v].reduce(math.max) * 1.1;
    double y(double v) => top <= 0 ? size.height - 4 : size.height - 4 - v / top * (size.height - 8);
    double x(int i) => samples.length == 1 ? size.width / 2 : i * size.width / (samples.length - 1);

    for (final (v, c) in refs) {
      if (v == null) continue;
      final line = Path()
        ..moveTo(0, y(v))
        ..lineTo(size.width, y(v));
      canvas.drawPath(
        _dashes(line, 5, 5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = c,
      );
    }

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Path? path;
    for (final (i, v) in samples.indexed) {
      if (v == null) {
        if (path != null) canvas.drawPath(path, paint);
        path = null;
      } else if (path == null) {
        path = Path()..moveTo(x(i), y(v));
        // an isolated point is still visible
        canvas.drawCircle(Offset(x(i), y(v)), 1.25, Paint()..color = color);
      } else {
        path.lineTo(x(i), y(v));
      }
    }
    if (path != null) canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_Line o) => o.samples != samples || o.color != color || !listEquals(o.refs, refs);
}

/// What the colours of a chart are, under it: a dashed line, or a square.
class ChartKey extends StatelessWidget {
  const ChartKey({super.key, required this.items});
  final List<({Color color, String text, bool dashed})> items;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Wrap(
      spacing: 20,
      runSpacing: 4,
      children: [
        for (final item in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              CustomPaint(
                size: item.dashed ? const Size(16, 2) : const Size(10, 10),
                painter: _KeyMark(item.color, dashed: item.dashed),
              ),
              Flexible(
                child: Text(item.text, style: AppText.small.copyWith(color: context.dim)),
              ),
            ],
          ),
      ],
    ),
  );
}

class _KeyMark extends CustomPainter {
  _KeyMark(this.color, {required this.dashed});
  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    if (dashed) {
      for (final x in [0.0, 10.0]) {
        canvas.drawRect(Rect.fromLTWH(x, 0, 6, size.height), paint);
      }
    } else {
      canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3)), paint);
    }
  }

  @override
  bool shouldRepaint(_KeyMark o) => o.color != color || o.dashed != dashed;
}

/// One bar per day, oldest first; the last one, today, is not over yet and is
/// paler. [split] stands on top as a second series.
class DailyBars extends StatelessWidget {
  const DailyBars({super.key, required this.values, this.split, this.height = 88, required this.semanticLabel});
  final List<num> values;
  final List<num>? split;
  final double height;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _Bars(values, split, context.colors.primary, context.links.relay.mark)),
    ),
  );
}

class _Bars extends CustomPainter {
  _Bars(this.values, this.split, this.color, this.splitColor);
  final List<num> values;
  final List<num>? split;
  final Color color, splitColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    num second(int i) => split != null && i < split!.length ? split![i] : 0;
    final top = [for (final (i, v) in values.indexed) v + second(i)].reduce(math.max);
    if (top <= 0) return;
    const gap = 2.0, radius = Radius.circular(2);
    final w = (size.width - gap * (values.length - 1)) / values.length;
    // 2 are left for the least heights and the space between the series
    final scale = (size.height - 2) / top;
    for (final (i, v) in values.indexed) {
      final x = i * (w + gap), h = math.max(v * scale, 1.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - h, w, h), radius),
        Paint()..color = i == values.length - 1 ? color.withValues(alpha: .6) : color,
      );
      if (second(i) > 0) {
        final h2 = math.max(second(i) * scale, 1.5);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - h - 1 - h2, w, h2), radius), Paint()..color = splitColor);
      }
    }
  }

  @override
  bool shouldRepaint(_Bars o) => o.values != values || o.split != split || o.color != color || o.splitColor != splitColor;
}

/// The colour of one step of availability ([seqStep]): the more online, the
/// closer to primary. -1 = no data (a low tick), 0 = offline all the time.
Color _stepColor(BuildContext context, int step) {
  final c = context.colors;
  Color mix(double t) => Color.lerp(c.surfaceContainerHighest, c.primary, t)!;
  return switch (step) {
    -1 => c.surfaceContainerHighest,
    0 => context.links.offline.mark,
    1 => mix(.15),
    2 => mix(.35),
    3 => mix(.55),
    4 => mix(.75),
    _ => c.primary,
  };
}

/// [source] cut into dashes of [on] with gaps of [off].
Path _dashes(Path source, double on, double off) {
  final out = Path();
  for (final m in source.computeMetrics()) {
    var d = 0.0;
    while (d < m.length) {
      out.addPath(m.extractPath(d, d + on), Offset.zero);
      d += on + off;
    }
  }
  return out;
}
