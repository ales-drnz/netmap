// The navigation: the sections and the menu in a bar that floats over the
// page, at the top of a wide window and at the bottom of a narrow one.
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/theme.dart';
import 'pressable.dart';

/// One section. `badge`: how many things wait there, with `badgeLabel` to say
/// what they are.
typedef NavDestination = ({IconData icon, String label, int badge, String? badgeLabel});

class NavToolbar extends StatelessWidget {
  const NavToolbar({
    super.key,
    required this.destinations,
    required this.selected,
    required this.onSelected,
    required this.menuOpen,
    required this.onMenu,
    this.menuFocus,
  });
  final List<NavDestination> destinations;

  /// the current section; -1 = none
  final int selected;
  final ValueChanged<int> onSelected;
  final bool menuOpen;
  final VoidCallback onMenu;
  final FocusNode? menuFocus;

  /// the widest it gets at the bottom
  static const double narrowMax = 480;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final narrow = WindowSize.of(context) != WindowSize.expanded;
    final items = [
      for (final (i, d) in destinations.indexed)
        _Item(
          narrow: narrow,
          icon: d.icon,
          text: d.label,
          label: d.badge > 0 ? '${d.label}, ${d.badgeLabel}: ${d.badge}' : d.label,
          current: i == selected,
          badge: d.badge,
          onPressed: () => onSelected(i),
        ),
      _Item(
        narrow: narrow,
        icon: Symbols.more_horiz_rounded,
        text: narrow ? l.more : null,
        label: l.more,
        expanded: menuOpen,
        focusNode: menuFocus,
        onPressed: onMenu,
      ),
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l.navMain,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: narrow ? narrowMax : double.infinity),
        child: Container(
          height: narrow ? toolbarNarrowHeight : toolbarHeight,
          padding: const EdgeInsets.all(8),
          decoration: ShapeDecoration(color: context.colors.primaryContainer, shape: const StadiumBorder()),
          child: narrow
              ? Row(spacing: 2, children: [for (final item in items) Expanded(child: item)])
              : Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: items),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.narrow,
    required this.icon,
    required this.text,
    required this.label,
    required this.onPressed,
    this.current,
    this.badge = 0,
    this.expanded,
    this.focusNode,
  });
  final bool narrow;
  final IconData icon;

  /// null = the icon alone, with [label] as its tooltip
  final String? text;
  final String label;
  final VoidCallback onPressed;
  final bool? current;
  final int badge;
  final bool? expanded;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final on = current ?? false;
    final light = context.colors.onPrimaryContainer;
    final ink = on ? onToolbarPill : light;
    final mark = Icon(icon, fill: on ? 1 : 0);
    return Pressable(
      onPressed: onPressed,
      label: label,
      tooltip: text == null ? label : null,
      selected: current,
      expanded: expanded,
      focusNode: focusNode,
      // the same light, seen through: the pill fades in and out of itself
      color: on ? light : light.withValues(alpha: 0),
      foreground: ink,
      ringColor: ink,
      ringOffset: on ? -5 : -1,
      corners: Corners.all(narrow ? 28 : 24),
      pressedCorners: Corners.all(Corners.pressed),
      minSize: Size(minTarget, narrow ? 56 : minTarget),
      padding: EdgeInsets.symmetric(horizontal: narrow ? 2 : (text == null ? 12 : 16)),
      child: narrow
          ? Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 2,
                  children: [
                    mark,
                    // large text grows until it fills the bar
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 24),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(text!, maxLines: 1, style: AppText.toolbarSmall),
                      ),
                    ),
                  ],
                ),
                if (badge > 0)
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Transform.translate(
                        offset: const Offset(15, -5),
                        child: _Badge(badge, on: on, height: 18),
                      ),
                    ),
                  ),
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                mark,
                if (text != null) Text(text!, maxLines: 1, style: AppText.label),
                if (badge > 0) _Badge(badge, on: on, height: 20),
              ],
            ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.count, {required this.on, required this.height});
  final int count;

  /// on the light pill
  final bool on;
  final double height;

  @override
  Widget build(BuildContext context) {
    final light = context.colors.onPrimaryContainer;
    return Container(
      constraints: BoxConstraints(minWidth: height, minHeight: height, maxHeight: height),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: ShapeDecoration(color: on ? onToolbarPill : light, shape: const StadiumBorder()),
      child: Center(
        widthFactor: 1,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('$count', style: AppText.tinyStrong.copyWith(color: on ? light : onToolbarPill)),
        ),
      ),
    );
  }
}
