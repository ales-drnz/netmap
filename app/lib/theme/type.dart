// The type scale: Roboto Flex, whose weight, width and optical size are axes,
// and Roboto Mono for addresses and ids.
//
// The styles carry no colour: text takes the one of the block it is in.
import 'package:material_ui/material_ui.dart';

const String fontText = 'RobotoFlex';
const String fontMono = 'RobotoMono';

const _tabular = [FontFeature.tabularFigures()];

TextStyle _flex(double size, double line, double weight, {double width = 100, double spacing = 0, bool tabular = false}) => TextStyle(
  fontFamily: fontText,
  fontSize: size,
  height: line / size,
  letterSpacing: spacing,
  leadingDistribution: TextLeadingDistribution.even,
  fontWeight: _nearest(weight),
  fontVariations: [FontVariation.weight(weight), FontVariation.width(width), FontVariation.opticalSize(size)],
  fontFeatures: tabular ? _tabular : null,
);

FontWeight _nearest(double weight) => FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)];

/// Every text style of the app. The pairs (hero and [heroSmall] apart) are for
/// the width of the window or of the block: see each one.
abstract final class AppText {
  /// the number of a page; [heroNarrow] under 1080
  static final hero = _flex(96, 92, 800, width: 112, spacing: -3, tabular: true);
  static final heroNarrow = _flex(80, 92, 800, width: 112, spacing: -3, tabular: true);

  /// what follows it: "/12"
  static final heroSmall = _flex(45, 48, 640, width: 112, spacing: -1, tabular: true);

  /// the word of a link, a page's title; [wordNarrow] under 1080
  static final word = _flex(45, 48, 800, width: 116, spacing: -.6);
  static final wordNarrow = _flex(36, 40, 800, width: 116, spacing: -.6);

  /// a device's name in its header; [deviceNameWide] in a detail of 700 or more
  static final deviceName = _flex(32, 38, 780, width: 112, spacing: -.3);
  static final deviceNameWide = _flex(45, 50, 780, width: 112, spacing: -.3);

  /// the count of a lane; [laneCountSmall] in the small steps and on phones
  static final laneCount = _flex(40, 44, 760, width: 110, spacing: -.3, tabular: true);
  static final laneCountSmall = _flex(28, 32, 760, width: 110, spacing: -.3, tabular: true);

  /// days, large headings; [sectionSmall] for days on phones
  static final section = _flex(28, 36, 720, width: 110);
  static final sectionSmall = _flex(22, 28, 720, width: 110);

  /// the label of the number of a page
  static final heroLabel = _flex(24, 36, 720, width: 110);

  /// a number among others; [statWide] in a detail of 700 or more
  static final stat = _flex(24, 28, 760, width: 110, spacing: -.3, tabular: true);
  static final statWide = _flex(32, 40, 760, width: 110, spacing: -.3, tabular: true);

  static final tileCount = _flex(22, 26, 760, width: 110, spacing: -.3, tabular: true);

  /// the value at the end of an event; [eventValueSmall] on phones
  static final eventValue = _flex(20, 24, 760, width: 110, spacing: -.3, tabular: true);
  static final eventValueSmall = _flex(16, 24, 760, width: 110, spacing: -.3, tabular: true);

  static final title = _flex(16, 24, 680, width: 102);

  /// plain text of 16, beside a [title]
  static final lead = _flex(16, 24, 400);
  static final name = _flex(15, 20, 600);

  /// the sentence of an event
  static final sentence = _flex(15, 20, 400);
  static final body = _flex(14, 20, 400);

  /// [body] a little stronger: the words of a choice
  static final choice = _flex(14, 20, 560);
  static final label = _flex(14, 20, 680);
  static final small = _flex(13, 18, 400);

  /// a state's word on the second line of a row
  static final smallStrong = _flex(13, 18, 640);

  /// axes, bands, the phone's toolbar: the smallest text there is
  static final tiny = _flex(12, 16, 400, tabular: true);
  static final tinyStrong = _flex(12, 16, 640);

  /// the words of the phone toolbar: narrow, for "Dispositivi" to stay inside its pill
  static final toolbarSmall = _flex(12, 16, 640, width: 88);

  /// addresses and ids; the arrow of a route comes from the text font
  static TextStyle mono(double size, double line, {FontWeight weight = FontWeight.w400}) => TextStyle(
    fontFamily: fontMono,
    fontFamilyFallback: const [fontText],
    fontSize: size,
    height: line / size,
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: 0,
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
  );
  static final address = mono(22, 28, weight: FontWeight.w500);
  static final monoBody = mono(14, 20);
  static final monoSmall = mono(13, 18);
  static final monoTiny = mono(12, 16);
}

extension Heavier on TextStyle {
  /// the same style in another weight of the variable font
  TextStyle weight(double weight) => copyWith(
    fontWeight: _nearest(weight),
    fontVariations: [FontVariation.weight(weight), ...?fontVariations?.where((v) => v.axis != 'wght')],
  );
}

/// What Material's own parts read (text fields, tooltips, toasts).
TextTheme netmapTextTheme() => TextTheme(
  displayLarge: AppText.hero,
  displayMedium: AppText.word,
  displaySmall: AppText.wordNarrow,
  headlineLarge: AppText.deviceName,
  headlineMedium: AppText.section,
  headlineSmall: AppText.stat,
  titleLarge: AppText.sectionSmall,
  titleMedium: AppText.title,
  titleSmall: AppText.name,
  bodyLarge: AppText.lead,
  bodyMedium: AppText.body,
  bodySmall: AppText.small,
  labelLarge: AppText.label,
  labelMedium: AppText.tinyStrong,
  labelSmall: AppText.tiny,
);
