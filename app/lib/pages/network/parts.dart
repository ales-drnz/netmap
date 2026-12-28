// What the sections of the Network page are made of.
import 'package:material_ui/material_ui.dart';

import '../../theme/theme.dart';
import '../../widgets/section.dart';

/// A heading and its box.
class BoxSection extends StatelessWidget {
  const BoxSection({super.key, required this.title, this.first = false, this.padding, required this.child});
  final String title;

  /// see [SectionHeader.first]
  final bool first;
  final EdgeInsetsGeometry? padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(title, first: first),
      ContentBox(padding: padding, child: child),
    ],
  );
}

/// The columns of a chart with a row for each thing: name, track, value.
@immutable
class ChartColumns {
  const ChartColumns._(this.name, this.value, this.extra, this.gap, this.stacked);

  factory ChartColumns(BuildContext context, {required double name, required double value, double extra = 0, double gap = 12}) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return ChartColumns._(name * scale, value * scale, extra * scale, gap, scale > 1.3);
  }

  /// a device on each row, with one more value after the first if [extra]
  factory ChartColumns.devices(BuildContext context, {bool extra = false}) => WindowSize.of(context) == WindowSize.compact
      ? ChartColumns(context, name: 92, value: 48, extra: extra ? 36 : 0, gap: 8)
      : ChartColumns(context, name: 148, value: 64, extra: extra ? 52 : 0);

  final double name, value, extra, gap;

  /// large text: the track goes under the name and the value
  final bool stacked;

  /// what the track leaves at its two sides
  double get before => stacked ? 0 : name + gap;
  double get after => stacked ? 0 : gap + value + (extra > 0 ? gap + extra : 0);
}

class ChartRow extends StatelessWidget {
  const ChartRow({
    super.key,
    required this.columns,
    required this.name,
    required this.track,
    required this.value,
    this.extra,
    this.nameStyle,
    this.minHeight = 36,
  });
  final ChartColumns columns;
  final String name;
  final Widget track;
  final String value;
  final String? extra;
  final TextStyle? nameStyle;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final strong = AppText.body.weight(600).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final label = Text(name, style: nameStyle ?? AppText.small);
    final number = Text(value, textAlign: TextAlign.end, style: strong);
    final more = Text(
      extra ?? '',
      textAlign: TextAlign.end,
      style: strong.copyWith(color: context.colors.error),
    );
    if (columns.stacked) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            Wrap(alignment: WrapAlignment.spaceBetween, spacing: 16, children: [label, number, if (extra != null) more]),
            track,
          ],
        ),
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Row(
        spacing: columns.gap,
        children: [
          SizedBox(width: columns.name, child: label),
          Expanded(child: track),
          SizedBox(width: columns.value, child: number),
          if (columns.extra > 0) SizedBox(width: columns.extra, child: more),
        ],
      ),
    );
  }
}

/// How much of the most: a bar from the start of the track.
class RankBar extends StatelessWidget {
  const RankBar(this.fraction, {super.key});
  final double fraction;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    alignment: AlignmentDirectional.centerStart,
    widthFactor: fraction.clamp(.02, 1),
    child: SizedBox(
      height: 16,
      child: DecoratedBox(
        decoration: BoxDecoration(color: context.colors.primary, borderRadius: Corners.all(Corners.inner)),
      ),
    ),
  );
}
