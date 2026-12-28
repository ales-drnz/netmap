// The frame around every page: the floating toolbar and its menu.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../data/live.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart';
import '../widgets/nav_toolbar.dart';
import '../widgets/page_frame.dart';
import 'menu_panel.dart';

const _routes = ['/', '/devices', '/activity', '/network'];

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final _more = FocusNode(debugLabel: 'more');
  bool _menu = false;

  /// a press with the mouse or a finger does not move the focus to the button
  bool _byKeyboard = false;

  int get _selected {
    if (widget.location == '/') return 0;
    for (var i = 1; i < _routes.length; i++) {
      if (widget.location.startsWith(_routes[i])) return i;
    }
    return -1;
  }

  void _close({bool refocus = false}) {
    if (!_menu) return;
    setState(() => _menu = false);
    if (refocus) _more.requestFocus();
  }

  /// the browser's back button, too, leaves the menu behind
  @override
  void didUpdateWidget(AppShell old) {
    super.didUpdateWidget(old);
    if (old.location != widget.location) _menu = false;
  }

  @override
  void dispose() {
    _more.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final wide = WindowSize.of(context) == WindowSize.expanded;
    final waiting = ref.watch(networkProvider.select((n) => n?.snap.pending.length ?? 0));
    final toolbar = NavToolbar(
      destinations: [
        (icon: Symbols.hub_rounded, label: l.navMap, badge: 0, badgeLabel: null),
        (icon: Symbols.devices_rounded, label: l.navDevices, badge: 0, badgeLabel: null),
        (icon: Symbols.history_rounded, label: l.navActivity, badge: waiting, badgeLabel: l.actWaiting),
        (icon: Symbols.lan_rounded, label: l.navNetwork, badge: 0, badgeLabel: null),
      ],
      selected: _selected,
      onSelected: (i) {
        _close();
        // Another page opens from its start; only the map is found where it
        // was, and what the browser's back button leads to.
        if (i != 0 && i != _selected) ref.invalidate(placeProvider(_routes[i]));
        context.go(_routes[i]);
      },
      menuOpen: _menu,
      onMenu: () => _menu
          ? _close()
          : setState(() {
              _menu = true;
              _byKeyboard = _more.hasFocus;
            }),
      menuFocus: _more,
    );

    return Focus(
      autofocus: true,
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(child: widget.child),
            // centred; taps beside it reach the page below
            Positioned(
              left: 16,
              right: 16,
              top: wide ? 24 : null,
              bottom: wide ? null : 16,
              child: SafeArea(
                top: wide,
                bottom: !wide,
                child: Center(
                  heightFactor: 1,
                  child: TapRegion(
                    groupId: _more,
                    child: wide ? FittedBox(fit: BoxFit.scaleDown, child: toolbar) : toolbar,
                  ),
                ),
              ),
            ),
            if (_menu)
              Positioned.fill(
                child: SafeArea(
                  child: Padding(
                    // beside the toolbar: 8 under it, 16 over it
                    padding: wide ? const EdgeInsets.fromLTRB(16, 96, 16, 16) : const EdgeInsets.fromLTRB(16, 16, 16, 104),
                    child: Align(
                      alignment: wide ? Alignment.topCenter : Alignment.bottomCenter,
                      child: TapRegion(
                        groupId: _more,
                        // the tap that closes it does nothing else
                        consumeOutsideTaps: true,
                        onTapOutside: (_) => _close(),
                        child: Arrive(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: MenuPanel.width),
                            child: MenuPanel(
                              byKeyboard: _byKeyboard,
                              onClose: () => _close(refocus: _byKeyboard),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
