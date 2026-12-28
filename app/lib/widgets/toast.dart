// A short message over the page, as wide as its words (look: snackBarTheme).
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

void showToast(BuildContext context, String text) {
  const side = 20.0;
  final painter = TextPainter(
    text: TextSpan(text: text, style: AppText.body),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = math.min(painter.width.ceilToDouble() + 2 * side + 2, MediaQuery.widthOf(context) - 32);
  painter.dispose();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: side, vertical: 14),
        content: Text(text),
      ),
    );
}
