// Every text/background pair the app uses, measured with the WCAG formula in
// both themes: 4.5:1 for text, 3:1 for shapes, lines and icons.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/theme/theme.dart';

void main() {
  for (final b in Brightness.values) {
    final t = netmapTheme(b);
    final c = t.colorScheme;
    final l = t.extension<LinkColors>()!;
    void check(double least, List<(String, Color, Color)> pairs) {
      for (final (name, fg, bg) in pairs) {
        expect(contrastRatio(fg, bg), greaterThanOrEqualTo(least), reason: name);
      }
    }

    group(b.name, () {
      test('text on surfaces ≥ 4.5', () {
        for (final (name, bg) in [
          ('surface', c.surface),
          ('surfaceContainer', c.surfaceContainer),
          ('surfaceContainerHigh', c.surfaceContainerHigh),
        ]) {
          check(4.5, [('onSurface on $name', c.onSurface, bg), ('onSurfaceVariant on $name', c.onSurfaceVariant, bg)]);
        }
        // the state's word in a row, "+12%", a service that does not answer
        for (final (name, bg) in [('surface', c.surface), ('surfaceContainer', c.surfaceContainer)]) {
          check(4.5, [
            for (final s in DeviceStatus.values) ('the word of ${s.name} on $name', l.of(s).word, bg),
            ('primary on $name', c.primary, bg),
            ('error on $name', c.error, bg),
          ]);
        }
      });

      test('text on containers ≥ 4.5', () {
        check(4.5, [
          ('onPrimary', c.onPrimary, c.primary),
          ('onPrimaryContainer', c.onPrimaryContainer, c.primaryContainer),
          ('rows of NumberHero', c.onPrimaryContainer, heroRowColor),
          ('the toolbar\'s pill', onToolbarPill, c.onPrimaryContainer),
          ('onSecondaryContainer', c.onSecondaryContainer, c.secondaryContainer),
          ('onErrorContainer', c.onErrorContainer, c.errorContainer),
          ('onInverseSurface', c.onInverseSurface, c.inverseSurface),
          for (final s in DeviceStatus.values) ('on the container of ${s.name}', l.of(s).onContainer, l.of(s).container),
          // the address is written on the mark
          for (final s in DeviceStatus.values)
            if (s != DeviceStatus.inactive) ('on the mark of ${s.name}', l.of(s).onMark, l.of(s).mark),
        ]);
      });

      test('shapes, icons and lines ≥ 3', () {
        for (final s in DeviceStatus.values) {
          final tone = l.of(s);
          check(3, [
            ('icon in ${s.name}', tone.onMark, tone.mark),
            ('${s.name} on surface', tone.mark, c.surface),
            ('${s.name} on surfaceContainer', tone.mark, c.surfaceContainer),
            ('${s.name} on a person\'s band', tone.mark, c.surfaceContainerHigh),
            ('${s.name} on its container', tone.mark, tone.container),
          ]);
        }
        check(3, [
          ('focus ring', c.primary, c.surface),
          ('focus ring on the menu', c.primary, c.surfaceContainerHigh),
          ('focus ring of the toolbar', c.onPrimaryContainer, c.primaryContainer),
          ('chart line', c.primary, c.surfaceContainer),
        ]);
      });
    });
  }

  test('text on a colour the theme does not choose is black or white, whichever reads better', () {
    expect(inkOn(const Color(0xFFFFE082)), Colors.black);
    expect(inkOn(const Color(0xFF1A237E)), Colors.white);
    for (var g = 0; g < 256; g += 15) {
      final bg = Color.fromARGB(255, g, g, g);
      expect(contrastRatio(inkOn(bg), bg), greaterThanOrEqualTo(4.5));
    }
  });
}
