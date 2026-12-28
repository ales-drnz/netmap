// A name and its value, with a button to copy it where that helps.
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'icon_action.dart';
import 'segmented_list.dart';
import 'tone_block.dart';

/// In a [SegmentedList].
class FactRow extends StatelessWidget {
  const FactRow({
    super.key,
    required this.label,
    required this.value,
    this.note,
    this.mono = false,
    this.strong = false,
    this.valueColor,
    this.copy,
    this.labelWidth,
  });
  final String label;
  final String value;

  /// a second, quieter line
  final String? note;
  final bool mono;
  final bool strong;
  final Color? valueColor;

  /// what the button copies; no button without
  final String? copy;

  /// 132, and 112 on a phone, by default
  final double? labelWidth;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final phone = WindowSize.of(context) == WindowSize.compact;
    final style = mono ? AppText.monoBody : (strong ? AppText.label : AppText.body);
    final name = Text(label, style: AppText.body.copyWith(color: context.dim));
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: style.copyWith(color: valueColor)),
        if (note != null) Text(note!, style: AppText.small.copyWith(color: context.dim)),
      ],
    );
    return Segment(
      minHeight: minTarget,
      // the button is as tall as the row, and reaches 4 from its end
      padding: copy == null ? const EdgeInsets.symmetric(horizontal: 16, vertical: 6) : const EdgeInsets.only(left: 16, right: 4),
      child: Row(
        children: [
          Expanded(
            // with large text the value goes under its name
            child: scale > 1.3
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [name, content]),
                  )
                : Row(
                    children: [
                      SizedBox(width: (labelWidth ?? (phone ? 112 : 132)) * scale, child: name),
                      const SizedBox(width: Gaps.row),
                      Expanded(child: content),
                    ],
                  ),
          ),
          if (copy != null) CopyButton(text: copy!),
        ],
      ),
    );
  }
}
