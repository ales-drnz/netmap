// The menu: theme and language, one tap away, and the version.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/theme.dart';
import '../widgets/connected_group.dart';
import '../widgets/tone_block.dart';
import 'settings.dart';
import 'version.dart';

class MenuPanel extends ConsumerStatefulWidget {
  const MenuPanel({super.key, required this.onClose, this.byKeyboard = false});

  /// Escape
  final VoidCallback onClose;

  /// opened by the keyboard, which goes on from the first choice
  final bool byKeyboard;

  static const double width = 360;

  @override
  ConsumerState<MenuPanel> createState() => _MenuPanelState();
}

class _MenuPanelState extends ConsumerState<MenuPanel> {
  final _scope = FocusScopeNode(debugLabel: 'menu');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.byKeyboard ? _scope.nextFocus() : _scope.requestFocus();
    });
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final c = context.colors;
    Widget heading(String text, {double before = 8}) => Padding(
      padding: EdgeInsets.only(top: before),
      child: Semantics(container: true, header: true, child: Text(text, style: AppText.title)),
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): widget.onClose},
      child: FocusScope(
        node: _scope,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          scopesRoute: true,
          namesRoute: true,
          label: l.more,
          child: ToneBlock(
            color: c.surfaceContainerHigh,
            child: SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  heading(l.theme, before: 0),
                  ConnectedGroup<ThemeMode>(
                    label: l.theme,
                    color: c.surface,
                    items: [(ThemeMode.system, l.themeSystem), (ThemeMode.light, l.themeLight), (ThemeMode.dark, l.themeDark)],
                    value: ref.watch(themeModeProvider),
                    onChanged: ref.read(themeModeProvider.notifier).set,
                  ),
                  heading(l.language),
                  ConnectedGroup<String?>(
                    label: l.language,
                    color: c.surface,
                    // a language is written in itself
                    items: [(null, l.languageSystem), ('it', 'Italiano'), ('en', 'English')],
                    value: ref.watch(localeProvider)?.languageCode,
                    onChanged: (code) => ref.read(localeProvider.notifier).set(code == null ? null : Locale(code)),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(l.version(appVersion), style: AppText.body.copyWith(color: context.dim)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
