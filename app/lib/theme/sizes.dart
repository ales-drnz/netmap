// Spacing, window sizes and the frame every page shares.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// compact: a phone, one column. medium: one column, short blocks side by
/// side. expanded: a pane on the left, the content on the right.
enum WindowSize {
  compact,
  medium,
  expanded;

  static const double mediumFrom = 600;
  static const double expandedFrom = 1080;

  static WindowSize of(BuildContext context) {
    final w = MediaQuery.widthOf(context);
    return w < mediumFrom ? compact : (w < expandedFrom ? medium : expanded);
  }
}

abstract final class Gaps {
  /// between the parts of one list or group
  static const double segment = 2;

  /// between the blocks of a pane, between lanes
  static const double block = 8;

  /// inside a row
  static const double row = 16;

  /// between panes, inside a block
  static const double pane = 24;

  /// before a heading, and [afterHeading] after it
  static const double section = 32;
  static const double afterHeading = 12;
}

/// The least size of anything that can be touched.
const double minTarget = 48;

/// Height of the toolbar at the top of a wide window, and of the bars that
/// float over the map; [toolbarNarrowHeight] at the bottom of a narrow one.
const double toolbarHeight = 64;
const double toolbarNarrowHeight = 72;

/// Where a page's parts go, from the width of the window.
@immutable
class PageGeometry {
  const PageGeometry(this.width);
  factory PageGeometry.of(BuildContext context) => PageGeometry(MediaQuery.widthOf(context));

  final double width;

  bool get expanded => width >= WindowSize.expandedFrom;

  /// the widest frame: 400 + 24 + 1104, centred under the toolbar
  static const double frame = 1528;

  /// the widest single column
  static const double column = 840;

  /// from the side of the window to the content
  double get edge =>
      expanded ? math.max(Gaps.pane, (width - frame) / 2) : math.max(width < WindowSize.mediumFrom ? 16 : 24, (width - column) / 2);

  /// the left pane (expanded only)
  double get pane => width < 1280 ? 360 : 400;

  /// where the content on the right starts
  double get contentStart => edge + pane + Gaps.pane;

  /// the widest content on the right
  static const double contentMax = 1104;

  /// from the top of the window to the page; 32 under the toolbar when it is
  /// at the top
  double get top => expanded ? toolbarSpace : (width < WindowSize.mediumFrom ? 24 : 32);

  /// left free under the page
  double get bottom => expanded ? 48 : toolbarSpace;

  /// what the toolbar takes, with the air around it
  static const double toolbarSpace = 120;
}
