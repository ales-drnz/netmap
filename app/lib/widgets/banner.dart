// What a page has to say before anything else.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../data/live.dart';
import '../data/status.dart';
import '../l10n/app_localizations.dart';
import '../l10n/words.dart';
import '../theme/theme.dart';
import 'clock_text.dart';
import 'tone_block.dart';

/// Something is wrong (Netmap or ZTNET not answering, several devices dropped
/// together): what, and how old the data on screen is. PageFrame puts it on
/// every page; nothing when all is well.
class ProblemBanner extends ConsumerWidget {
  const ProblemBanner({super.key});

  /// whether there is something to say, for a layout that leaves room for it
  static bool shown(WidgetRef ref) => ref.watch(verdictProvider.select((v) => v.tone == Tone.danger));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verdict = ref.watch(verdictProvider);
    if (verdict.tone != Tone.danger) return const SizedBox.shrink();
    final l = L.of(context);
    final (icon, text, since) = switch (verdict.reason) {
      Stale(:final ztnet, :final since) => (Symbols.cloud_off_rounded, ztnet ? l.verdictZtnetDown : l.verdictServerDown, since),
      NetDrop(:final count) => (Symbols.group_off_rounded, count == null ? l.evNetdropMany : l.evNetdrop(count), null),
      _ => (Symbols.error_rounded, '', null),
    };
    return Semantics(
      container: true,
      liveRegion: true,
      child: _Message(
        icon: icon,
        color: context.colors.errorContainer,
        foreground: context.colors.onErrorContainer,
        title: text,
        body: since == null ? null : ClockText((l, now) => l.dataFrom(l.ago(since, now))),
      ),
    );
  }
}

/// Something Netmap cannot read. It is not a fault of the network, so it is
/// not coloured like one.
class Notice extends StatelessWidget {
  const Notice({super.key, required this.title, required this.text});
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) =>
      _Message(icon: Symbols.error_rounded, title: title, isHeader: true, body: Text(text), align: CrossAxisAlignment.start);
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    this.body,
    this.color,
    this.foreground,
    this.isHeader = false,
    this.align = CrossAxisAlignment.center,
  });
  final IconData icon;
  final String title;
  final Widget? body;
  final Color? color;
  final Color? foreground;
  final bool isHeader;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) => ToneBlock(
    color: color,
    foreground: foreground,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
    child: Row(
      crossAxisAlignment: align,
      children: [
        Icon(icon, size: 32, fill: 1),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: isHeader ? 8 : 0,
            children: [
              Semantics(
                container: true,
                header: isHeader,
                child: Text(title, style: AppText.title),
              ),
              if (body != null) DefaultTextStyle.merge(style: AppText.body, child: body!),
            ],
          ),
        ),
      ],
    ),
  );
}
