// A small text that follows the clock ("5 min ago"). It is the only thing that
// does, and it is drawn again only when its words change.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/live.dart';
import '../l10n/app_localizations.dart';

class ClockText extends ConsumerWidget {
  const ClockText(this.text, {super.key, this.style, this.textAlign});

  /// the words at [now] (epoch ms)
  final String Function(L l, int now) text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    return Text(ref.watch(clockProvider.select((now) => text(l, now))), style: style, textAlign: textAlign);
  }
}
