// The frame every page shares: where it starts, how wide it is, what scrolls.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'banner.dart';

/// Where each page is scrolled to, by its route: kept while others are open,
/// so that going back finds it there.
final placeProvider = Provider.family<PageStorageBucket, String>((ref, route) => PageStorageBucket());

/// The title, the banner when something is wrong, then [pane] and [content].
/// From 1080 the pane is on the left and the content on the right, each with
/// its own scroll; under 1080 they are one column.
class PageFrame extends ConsumerWidget {
  const PageFrame({
    super.key,
    required this.title,
    this.showTitle = true,
    this.lead,
    this.pane = const [],
    this.content = const [],
    this.contentKey,
    this.route,
  });

  /// the page's heading, and its name in the browser's tab
  final String title;

  /// false where another block is the heading (the map, a device)
  final bool showTitle;

  /// under 1080 only, before everything: the way back
  final Widget? lead;

  /// Laid out as they come into view. No space is added between them.
  final List<Widget> pane;
  final List<Widget> content;

  /// what [content] shows (a device's id): when it changes, the new content
  /// comes in from its start
  final Key? contentKey;

  /// the page's place is remembered under it (see [placeProvider]); without, it
  /// always starts from its beginning
  final String? route;

  /// room for the focus ring outside the blocks
  static const double _ring = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = PageGeometry.of(context);
    final safe = MediaQuery.paddingOf(context);
    final head = [
      if (showTitle)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Semantics(
            container: true,
            header: true,
            // one word: with very large text it gets smaller rather than broken
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(title, style: g.expanded ? AppText.word : AppText.wordNarrow),
            ),
          ),
        ),
      if (ProblemBanner.shown(ref))
        const Padding(
          padding: EdgeInsets.only(bottom: Gaps.block),
          child: ProblemBanner(),
        ),
    ];

    final Widget page;
    if (g.expanded) {
      Widget right = _Scroll(
        padding: EdgeInsets.fromLTRB(_ring, g.top + safe.top, g.edge, g.bottom),
        key: contentKey == null ? const PageStorageKey('content') : null,
        maxWidth: PageGeometry.contentMax,
        primary: true,
        children: content,
      );
      if (contentKey != null) right = Arrive(key: contentKey, child: right);
      page = Stack(
        children: [
          Positioned(
            left: g.edge - _ring,
            top: g.top + safe.top - _ring,
            bottom: 0,
            width: g.pane + 2 * _ring,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(Corners.block)),
              child: _Scroll(
                key: const PageStorageKey('pane'),
                padding: const EdgeInsets.fromLTRB(_ring, _ring, _ring, Gaps.pane),
                scrollbar: false,
                children: [...head, ...pane],
              ),
            ),
          ),
          Positioned(left: g.contentStart - _ring, top: 0, right: 0, bottom: 0, child: right),
        ],
      );
    } else {
      page = _Scroll(
        key: const PageStorageKey('page'),
        padding: EdgeInsets.fromLTRB(g.edge, g.top + safe.top, g.edge, g.bottom + safe.bottom),
        primary: true,
        scrollbar: false,
        children: [
          ?lead,
          ...head,
          ...pane,
          if (pane.isNotEmpty && content.isNotEmpty) SizedBox(height: WindowSize.of(context) == WindowSize.compact ? 24 : Gaps.section),
          ...content,
        ],
      );
    }
    // the browser tab says which page this is
    return Title(
      title: '$title · Netmap',
      color: context.colors.primary,
      child: route == null ? page : PageStorage(bucket: ref.watch(placeProvider(route!)), child: page),
    );
  }
}

class _Scroll extends StatelessWidget {
  const _Scroll({super.key, required this.children, required this.padding, this.primary = false, this.scrollbar = true, this.maxWidth});
  final List<Widget> children;
  final EdgeInsets padding;
  final bool primary;
  final bool scrollbar;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: ScrollConfiguration.of(context).copyWith(scrollbars: scrollbar),
    child: ListView(
      primary: primary,
      padding: padding,
      children: [
        for (final child in children)
          if (maxWidth == null)
            child
          else
            Align(
              alignment: Alignment.topLeft,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth!),
                child: child,
              ),
            ),
      ],
    ),
  );
}
