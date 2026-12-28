// While the first data is on its way: the shape of the page, and the only
// thing that moves without a touch.
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/theme.dart';
import 'page_frame.dart';
import 'section.dart';
import 'tone_block.dart';

/// A whole page that is loading; [title] is its name in the browser's tab.
class PageLoading extends StatelessWidget {
  const PageLoading({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final wide = WindowSize.of(context) == WindowSize.expanded;
    Widget block(double height) => ToneBlock(
      child: SizedBox(height: height, width: double.infinity),
    );
    return PageFrame(
      title: title,
      showTitle: false,
      pane: [
        Blocks(
          children: [
            LoadingBlock(space: wide ? 112 : 88),
            block(wide ? 176 : 64),
          ],
        ),
      ],
      content: [
        Blocks(children: [for (var i = 0; i < (wide ? 4 : 3); i++) block(wide ? 144 : 148)]),
      ],
    );
  }
}

/// The first block of a loading page: the shape and the word.
class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key, this.space = 0});

  /// left empty under them, for what will be there
  final double space;

  static const double _size = 56;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.primary;
    // Material's shape is 38 in a box of 48
    const box = _size * 48 / 38;
    return ToneBlock(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + space),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Row(
          children: [
            ExcludeSemantics(
              child: SizedBox.square(
                dimension: _size,
                child: Motion.reduced(context)
                    ? DecoratedBox(
                        decoration: ShapeDecoration(
                          color: color,
                          shape: MaterialShapeBorder(shape: loadingPolygon),
                        ),
                      )
                    : OverflowBox(
                        maxWidth: box,
                        maxHeight: box,
                        child: LoadingIndicator(
                          color: color,
                          constraints: const BoxConstraints.tightFor(width: box, height: box),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(child: Text(L.of(context).loading, style: AppText.section)),
          ],
        ),
      ),
    );
  }
}
