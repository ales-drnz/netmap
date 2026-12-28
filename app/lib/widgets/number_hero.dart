// The number that answers a page: who is online now, how many are waiting.
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'segmented_list.dart';
import 'tone_block.dart';

class NumberHero extends StatelessWidget {
  const NumberHero({super.key, required this.value, this.outOf, required this.label, this.note, this.rows = const []});
  final int value;

  /// "/12" after it
  final int? outOf;
  final String label;

  /// one more line under the label
  final String? note;

  /// what the number counts, in rows ([Segment]): then the label stands beside
  /// the number
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = WindowSize.of(context);
    final number = ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 6,
          children: [
            Text('$value', style: size == WindowSize.expanded ? AppText.hero : AppText.heroNarrow),
            if (outOf != null) Text('/$outOf', style: AppText.heroSmall),
          ],
        ),
      ),
    );
    Widget title(TextStyle style) => Semantics(
      container: true,
      header: true,
      label: '$label: $value${outOf == null ? '' : '/$outOf'}',
      excludeSemantics: true,
      child: Text(label, style: style),
    );

    final Widget content;
    if (rows.isEmpty) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          number,
          title(AppText.heroLabel),
          if (note != null) Text(note!, style: AppText.body),
        ],
      );
    } else {
      // with large text the label goes under the number, and the rows under both
      final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
      final head = large
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [number, title(AppText.section)])
          : Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 16,
              children: [
                Flexible(child: number),
                Flexible(
                  child: Padding(padding: const EdgeInsets.only(bottom: 8), child: title(AppText.section)),
                ),
              ],
            );
      final list = SegmentedList(color: heroRowColor, children: rows);
      content = size == WindowSize.medium && !large
          // the rows take all that the number leaves
          ? LayoutBuilder(
              builder: (context, box) => Row(
                spacing: 32,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * .4),
                    child: head,
                  ),
                  Expanded(child: list),
                ],
              ),
            )
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, spacing: 16, children: [head, list]);
    }
    return SizedBox(
      width: double.infinity,
      child: ToneBlock(color: c.primaryContainer, foreground: c.onPrimaryContainer, padding: const EdgeInsets.all(24), child: content),
    );
  }
}
