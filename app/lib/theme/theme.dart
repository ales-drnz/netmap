// Netmap's look in Material 3 Expressive. One import for the pages: the theme
// and every token (colours, type, shapes, sizes, motion).
import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'shapes.dart';
import 'type.dart';

export 'colors.dart';
export 'motion.dart';
export 'shapes.dart';
export 'sizes.dart';
export 'type.dart';

ThemeData netmapTheme(Brightness brightness) {
  final scheme = netmapScheme(brightness);
  final text = netmapTextTheme().apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
    fontFamily: fontText,
    textTheme: text,
    scaffoldBackgroundColor: scheme.surface,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    // hover and press are a plain layer (Pressable), never a ripple
    splashFactory: NoSplash.splashFactory,
    // flat: surfaces are told apart by tone, never by shadows or outlines
    shadowColor: Colors.transparent,
    iconTheme: IconThemeData(size: 24, weight: 500, opticalSize: 24, fill: 0, grade: 0, color: scheme.onSurface),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: scheme.primary,
      selectionColor: scheme.primary.withValues(alpha: .3),
      selectionHandleColor: scheme.primary,
    ),
    // a thin, quiet bar at the window's edge, no track
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(3),
      crossAxisMargin: 4,
      mainAxisMargin: 8,
      thumbColor: WidgetStatePropertyAll(scheme.surfaceContainerHighest),
      trackVisibility: const WidgetStatePropertyAll(false),
    ),
    // the toast: above the narrow toolbar
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: AppText.body.copyWith(color: scheme.onInverseSurface),
      shape: RoundedRectangleBorder(borderRadius: Corners.all(Corners.list)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 104),
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: AppText.small.copyWith(color: scheme.onInverseSurface),
      decoration: BoxDecoration(color: scheme.inverseSurface, borderRadius: Corners.all(Corners.group)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      waitDuration: const Duration(milliseconds: 400),
    ),
    extensions: [brightness == Brightness.light ? LinkColors.light : LinkColors.dark],
  );
}

extension ThemeShortcuts on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  LinkColors get links => Theme.of(this).extension<LinkColors>()!;
}
