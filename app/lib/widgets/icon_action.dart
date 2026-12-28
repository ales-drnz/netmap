// A round button with only an icon: close, clear, zoom, copy.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/theme.dart';
import 'pressable.dart';
import 'toast.dart';

class IconAction extends StatelessWidget {
  const IconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.label,
    this.foreground,
    this.focusableWhenDisabled = false,
  });
  final IconData icon;

  /// what it does, on hover and for screen readers
  final String tooltip;

  /// for screen readers, when it says more than [tooltip]
  final String? label;
  final VoidCallback? onPressed;

  /// the content's colour by default
  final Color? foreground;

  /// see [Pressable.focusableWhenDisabled]
  final bool focusableWhenDisabled;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onPressed,
    foreground: foreground ?? IconTheme.of(context).color,
    pressedCorners: Corners.all(Corners.pressed),
    tooltip: tooltip,
    label: label ?? tooltip,
    focusableWhenDisabled: focusableWhenDisabled,
    child: Icon(icon),
  );
}

/// Copies [text]: for two seconds its icon is a check, and a toast says what
/// was copied.
class CopyButton extends StatelessWidget {
  const CopyButton({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => CopyDone(
    text: text,
    builder: (context, done, copy) {
      final l = L.of(context);
      return IconAction(
        icon: done ? Symbols.check_rounded : Symbols.content_copy_rounded,
        tooltip: l.copy,
        label: '${l.copy} $text',
        onPressed: () async {
          await copy();
          if (context.mounted) showToast(context, '${l.copied}: $text');
        },
      );
    },
  );
}

/// The two states of whatever copies [text]: `done` is true for two seconds
/// after `copy`.
class CopyDone extends StatefulWidget {
  const CopyDone({super.key, required this.text, required this.builder});
  final String text;
  final Widget Function(BuildContext context, bool done, Future<void> Function() copy) builder;

  @override
  State<CopyDone> createState() => _CopyDoneState();
}

class _CopyDoneState extends State<CopyDone> {
  bool _done = false;
  Timer? _reset;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    setState(() => _done = true);
    _reset?.cancel();
    _reset = Timer(const Duration(seconds: 2), () => setState(() => _done = false));
  }

  @override
  void didUpdateWidget(CopyDone old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    _reset?.cancel();
    _done = false;
  }

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _done, _copy);
}
