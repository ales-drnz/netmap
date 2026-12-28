// How a page is put together: headings, boxes and what stands side by side.
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'tone_block.dart';

/// A heading: 32 before it (unless it is [first] in its pane), 12 after.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing, this.style, this.first = false});
  final String title;

  /// secondary text at the other end of the line
  final String? trailing;

  /// [AppText.title] by default
  final TextStyle? style;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: first ? 0 : Gaps.section, bottom: Gaps.afterHeading),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(container: true, header: true, child: Text(title, style: style ?? AppText.title)),
        ),
        if (trailing != null) ...[
          const SizedBox(width: Gaps.row),
          // short: it wraps only with very large text
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              trailing!,
              textAlign: TextAlign.end,
              style: AppText.body.copyWith(color: context.dim),
            ),
          ),
        ],
      ],
    ),
  );
}

/// A box for a chart or for text.
class ContentBox extends StatelessWidget {
  const ContentBox({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: ToneBlock(
      padding:
          padding ??
          (WindowSize.of(context) == WindowSize.compact
              ? const EdgeInsets.fromLTRB(16, 16, 16, 20)
              : const EdgeInsets.fromLTRB(24, 20, 24, 24)),
      child: child,
    ),
  );
}

/// The blocks of a pane, one under the other.
class Blocks extends StatelessWidget {
  const Blocks({super.key, required this.children, this.gap = Gaps.block});
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, spacing: gap, children: children);
}

/// Two columns where there is room for them ([from], the width of the place
/// and not of the window), one under the other otherwise.
class TwoColumns extends StatelessWidget {
  const TwoColumns({super.key, required this.start, required this.end, this.gap = Gaps.pane, this.narrowGap = 0, this.from = wideFrom});
  final Widget start;
  final Widget end;
  final double gap;

  /// between the two when they are one under the other
  final double narrowGap;
  final double from;

  /// where the detail of a device, too, takes its large cut
  static const double wideFrom = 700;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => box.maxWidth < from
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, spacing: narrowGap, children: [start, end])
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: [
              Expanded(child: start),
              Expanded(child: end),
            ],
          ),
  );
}
