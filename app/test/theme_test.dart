// The tokens: what the design fixes and a refactor must not move.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/theme/theme.dart';

String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

void main() {
  test('what the browser shows before the app has the same colours', () {
    final page = File('web/index.html').readAsStringSync().toLowerCase();
    final manifest = jsonDecode(File('web/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final light = netmapScheme(Brightness.light), dark = netmapScheme(Brightness.dark);
    expect(page, contains('content="${hex(light.surface)}" media="(prefers-color-scheme: light)"'));
    expect(page, contains('content="${hex(dark.surface)}" media="(prefers-color-scheme: dark)"'));
    expect(page, contains('background: ${hex(light.surface)}'));
    expect(page, contains('background: ${hex(dark.surface)}'));
    expect(page, contains('color: ${hex(light.primaryContainer)}'));
    expect(page, contains('color: ${hex(dark.primary)}'));
    expect(manifest['background_color'], hex(light.surface));
    expect(manifest['theme_color'], hex(light.primaryContainer));
  });

  test('the optical size of a text is its size', () {
    for (final s in [AppText.hero, AppText.word, AppText.deviceName, AppText.title, AppText.body, AppText.tiny]) {
      expect(s.fontVariations!.firstWhere((v) => v.axis == 'opsz').value, s.fontSize);
    }
    final heavier = AppText.sentence.weight(700).fontVariations!;
    expect(heavier.where((v) => v.axis == 'wght').single.value, 700);
    expect(heavier.map((v) => v.axis).toSet(), {'wght', 'wdth', 'opsz'});
  });

  test('no text is under 12', () {
    final t = netmapTextTheme();
    for (final s in [t.labelSmall!, t.labelMedium!, t.bodySmall!, AppText.tiny, AppText.monoTiny]) {
      expect(s.fontSize, greaterThanOrEqualTo(12));
    }
  });

  test('the four shapes: round is fine, the others say what is not', () {
    expect(statusPolygon(DeviceStatus.direct), statusPolygon(DeviceStatus.online));
    expect(statusPolygon(DeviceStatus.offline), statusPolygon(DeviceStatus.inactive));
    expect({for (final s in DeviceStatus.values) statusPolygon(s)}, hasLength(4));
  });

  test('large corners only at the ends of a list', () {
    const big = Radius.circular(16), small = Radius.circular(4);
    expect(segmentCorners(0, 3), const BorderRadius.vertical(top: big, bottom: small));
    expect(segmentCorners(1, 3), const BorderRadius.all(small));
    expect(segmentCorners(2, 3), const BorderRadius.vertical(top: small, bottom: big));
    expect(segmentCorners(0, 1), const BorderRadius.all(big));
  });

  test('the frame at every width', () {
    for (final (w, edge, pane, top) in [
      (390.0, 16.0, null, 24.0),
      (820.0, 24.0, null, 32.0),
      (1000.0, 80.0, null, 32.0),
      (1080.0, 24.0, 360.0, 120.0),
      (1280.0, 24.0, 400.0, 120.0),
      (1920.0, 196.0, 400.0, 120.0),
    ]) {
      final g = PageGeometry(w);
      expect(g.edge, edge, reason: '$w');
      expect(g.top, top, reason: '$w');
      expect(g.expanded, pane != null, reason: '$w');
      if (pane != null) expect(g.pane, pane, reason: '$w');
    }
    // the widest frame: pane, gap and content fill it exactly
    expect(const PageGeometry(1920).contentStart + PageGeometry.contentMax, 1920 - 196);
  });
}
