// The colours of Netmap: constants for the light and the dark theme, not a
// computed scheme. Only three container tones are used on screen, and the
// colours of the links stay in [LinkColors].
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/model.dart';

/// The rows inside a primary container block (NumberHero), in both themes.
const Color heroRowColor = Color(0xFF00505E);

/// Text and icons on the light pill of the toolbar, in both themes.
const Color onToolbarPill = Color(0xFF003A45);

const ColorScheme _light = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF004E5C),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFF00687A),
  onPrimaryContainer: Color(0xFF9BE7FC),
  secondary: Color(0xFF004E5C),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFB8DAE4),
  onSecondaryContainer: Color(0xFF0D2F37),
  error: Color(0xFFBA1A1A),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFFDAD6),
  onErrorContainer: Color(0xFF73000A),
  surface: Color(0xFFF7FAFB),
  onSurface: Color(0xFF181C1D),
  onSurfaceVariant: Color(0xFF3F484B),
  surfaceContainerLowest: Color(0xFFF7FAFB),
  surfaceContainerLow: Color(0xFFE6F0F3),
  surfaceContainer: Color(0xFFE6F0F3),
  surfaceContainerHigh: Color(0xFFD2DCDF),
  surfaceContainerHighest: Color(0xFFBEC8CB),
  outline: Color(0xFF6F797C),
  outlineVariant: Color(0xFFBEC8CB),
  inverseSurface: Color(0xFF2D3132),
  onInverseSurface: Color(0xFFEEF1F2),
  inversePrimary: Color(0xFF86D2E6),
);

const ColorScheme _dark = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF86D2E6),
  onPrimary: Color(0xFF003640),
  primaryContainer: Color(0xFF00687A),
  onPrimaryContainer: Color(0xFF9BE7FC),
  secondary: Color(0xFF86D2E6),
  onSecondary: Color(0xFF003640),
  secondaryContainer: Color(0xFF2B4B54),
  onSecondaryContainer: Color(0xFFD0EEF7),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690005),
  errorContainer: Color(0xFF93000A),
  onErrorContainer: Color(0xFFFFDAD6),
  surface: Color(0xFF101415),
  onSurface: Color(0xFFE0E3E4),
  onSurfaceVariant: Color(0xFFBEC8CB),
  surfaceContainerLowest: Color(0xFF101415),
  surfaceContainerLow: Color(0xFF182124),
  surfaceContainer: Color(0xFF182124),
  surfaceContainerHigh: Color(0xFF2D3639),
  surfaceContainerHighest: Color(0xFF3F484B),
  outline: Color(0xFF899296),
  outlineVariant: Color(0xFF3F484B),
  inverseSurface: Color(0xFFE0E3E4),
  onInverseSurface: Color(0xFF2D3132),
  inversePrimary: Color(0xFF004E5C),
);

ColorScheme netmapScheme(Brightness brightness) => brightness == Brightness.light ? _light : _dark;

/// The four roles of one link state, in the current theme: [mark] fills its
/// shape and draws its line, [container] fills a lane head or a header.
@immutable
class ToneSet {
  const ToneSet(this.mark, this.onMark, this.container, this.onContainer, {Color? word}) : word = word ?? mark;
  final Color mark;
  final Color onMark;
  final Color container;
  final Color onContainer;

  /// the state's word on a plain surface: the mark, except for Inactive,
  /// whose mark is too faint for text
  final Color word;

  static ToneSet lerp(ToneSet a, ToneSet b, double t) => ToneSet(
    Color.lerp(a.mark, b.mark, t)!,
    Color.lerp(a.onMark, b.onMark, t)!,
    Color.lerp(a.container, b.container, t)!,
    Color.lerp(a.onContainer, b.onContainer, t)!,
    word: Color.lerp(a.word, b.word, t),
  );

  @override
  bool operator ==(Object other) =>
      other is ToneSet &&
      other.mark == mark &&
      other.onMark == onMark &&
      other.container == container &&
      other.onContainer == onContainer &&
      other.word == word;

  @override
  int get hashCode => Object.hash(mark, onMark, container, onContainer, word);
}

/// The colours of the six link states: `context.links.of(status)`.
@immutable
class LinkColors extends ThemeExtension<LinkColors> {
  const LinkColors({
    required this.direct,
    required this.online,
    required this.relay,
    required this.oneWay,
    required this.offline,
    required this.inactive,
  });

  final ToneSet direct, online, relay, oneWay, offline, inactive;

  static const light = LinkColors(
    direct: ToneSet(Color(0xFF006C49), Color(0xFFFFFFFF), Color(0xFFB3F0CE), Color(0xFF002113)),
    online: ToneSet(Color(0xFF004E5C), Color(0xFFFFFFFF), Color(0xFFBAEAF9), Color(0xFF001F26)),
    relay: ToneSet(Color(0xFF765A25), Color(0xFFFFFFFF), Color(0xFFF3E0C5), Color(0xFF231A0A)),
    oneWay: ToneSet(Color(0xFFAF2C3F), Color(0xFFFFFFFF), Color(0xFFFFDADA), Color(0xFF40000C)),
    offline: ToneSet(Color(0xFF5F696C), Color(0xFFFFFFFF), Color(0xFFD2DCDF), Color(0xFF181C1D)),
    inactive: ToneSet(Color(0xFF6F797C), Color(0xFFFFFFFF), Color(0xFFE6F0F3), Color(0xFF181C1D), word: Color(0xFF3F484B)),
  );

  static const dark = LinkColors(
    direct: ToneSet(Color(0xFF71DAA8), Color(0xFF003824), Color(0xFF135138), Color(0xFFC4F3D7)),
    online: ToneSet(Color(0xFF86D2E6), Color(0xFF003640), Color(0xFF1A4D59), Color(0xFFCCEEF8)),
    relay: ToneSet(Color(0xFFE7C182), Color(0xFF422C00), Color(0xFF54442A), Color(0xFFF3E0C5)),
    oneWay: ToneSet(Color(0xFFFFB3B5), Color(0xFF680019), Color(0xFF6E3539), Color(0xFFFFE1E1)),
    offline: ToneSet(Color(0xFF98A2A6), Color(0xFF101415), Color(0xFF2D3639), Color(0xFFE0E3E4)),
    inactive: ToneSet(Color(0xFF8B9599), Color(0xFF101415), Color(0xFF182124), Color(0xFFE0E3E4), word: Color(0xFFBEC8CB)),
  );

  ToneSet of(DeviceStatus s) => switch (s) {
    DeviceStatus.direct => direct,
    DeviceStatus.online => online,
    DeviceStatus.relay => relay,
    DeviceStatus.oneWay => oneWay,
    DeviceStatus.offline => offline,
    DeviceStatus.inactive => inactive,
  };

  @override
  LinkColors copyWith({ToneSet? direct, ToneSet? online, ToneSet? relay, ToneSet? oneWay, ToneSet? offline, ToneSet? inactive}) =>
      LinkColors(
        direct: direct ?? this.direct,
        online: online ?? this.online,
        relay: relay ?? this.relay,
        oneWay: oneWay ?? this.oneWay,
        offline: offline ?? this.offline,
        inactive: inactive ?? this.inactive,
      );

  @override
  LinkColors lerp(LinkColors? other, double t) => other == null
      ? this
      : LinkColors(
          direct: ToneSet.lerp(direct, other.direct, t),
          online: ToneSet.lerp(online, other.online, t),
          relay: ToneSet.lerp(relay, other.relay, t),
          oneWay: ToneSet.lerp(oneWay, other.oneWay, t),
          offline: ToneSet.lerp(offline, other.offline, t),
          inactive: ToneSet.lerp(inactive, other.inactive, t),
        );
}

/// WCAG 2 contrast ratio between two opaque colours (1 … 21).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + .05) / (math.min(la, lb) + .05);
}

/// Black or white, whichever reads better on [background] (a colour the theme
/// does not choose, like a service's own).
Color inkOn(Color background) =>
    contrastRatio(Colors.white, background) >= contrastRatio(Colors.black, background) ? Colors.white : Colors.black;
