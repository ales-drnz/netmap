// Beside the map, or over it in a narrow window: how you are connected, your
// address, and the services you can reach inside the network.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/live.dart';
import '../l10n/app_localizations.dart';
import '../l10n/words.dart';
import '../platform/open_url.dart';
import '../theme/theme.dart';
import '../widgets/icon_action.dart';
import '../widgets/link_shape.dart';
import '../widgets/pressable.dart';
import '../widgets/section.dart';
import '../widgets/tone_block.dart';

class HomeBlocks extends ConsumerWidget {
  const HomeBlocks({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final net = ref.watch(networkProvider);
    if (net == null) return const SizedBox.shrink();
    final window = WindowSize.of(context);
    final hero = LinkHero(net: net);
    if (net.snap.links.isEmpty) return hero;
    final services = Services(links: net.snap.links, now: net.now, window: window);
    return window == WindowSize.medium
        ? TwoColumns(from: 0, gap: Gaps.row, start: hero, end: services)
        : Blocks(children: [hero, services]);
  }
}

/// The answer of the page: how you are connected, in the colour of your link,
/// and your address to copy.
class LinkHero extends StatelessWidget {
  const LinkHero({super.key, required this.net});
  final NetworkView net;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final me = net.me;
    final window = WindowSize.of(context);
    final phone = window == WindowSize.compact;
    // (a viewer who is not a device of the network has no link: plain)
    final tone = me == null ? context.links.inactive : context.links.of(me.status);
    return SpringTo(
      value: tone,
      spring: Motion.defaultEffects,
      lerp: ToneSet.lerp,
      builder: (context, tone, child) =>
          ToneBlock(color: tone.container, foreground: tone.onContainer, padding: const EdgeInsets.all(Gaps.pane), child: child!),
      child: Blocks(
        gap: phone ? 12 : 16,
        children: [
          Row(
            spacing: 16,
            children: [
              if (me != null) LinkShape.device(me, size: phone ? 56 : 72),
              Expanded(child: Text(me == null ? net.snap.networkName : l.hello(me.ownerLabel), style: AppText.lead)),
            ],
          ),
          Semantics(
            container: true,
            header: true,
            child: _WholeWords(
              me == null ? l.meUnknownTitle : l.status(me.status),
              style: window == WindowSize.expanded ? AppText.word : AppText.wordNarrow,
            ),
          ),
          if (me?.ip case final ip?) AddressPill(ip: ip, tone: tone, height: phone ? 56 : 64),
        ],
      ),
    );
  }
}

/// Large text that is never broken inside a word: with a large text size it
/// grows only as long as its longest word fits.
class _WholeWords extends StatelessWidget {
  const _WholeWords(this.text, {required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final longest = painter.minIntrinsicWidth;
      painter.dispose();
      final size = style.fontSize!;
      return Text(
        text,
        style: style,
        textScaler: longest <= box.maxWidth ? scaler : TextScaler.linear(scaler.scale(size) / size * box.maxWidth / longest),
      );
    },
  );
}

/// Your address; a press copies it, and it says so itself for a moment.
class AddressPill extends StatelessWidget {
  const AddressPill({super.key, required this.ip, required this.tone, required this.height});
  final String ip;
  final ToneSet tone;
  final double height;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return CopyDone(
      text: ip,
      builder: (context, done, copy) => Pressable(
        onPressed: copy,
        color: tone.mark,
        foreground: tone.onMark,
        pressedCorners: Corners.all(Corners.list),
        minSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        align: null,
        tooltip: l.copyMyAddress,
        label: done ? l.addressCopied(ip) : '${l.copyMyAddress}, $ip',
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(done ? l.copied : ip, style: done ? AppText.sectionSmall.weight(500) : AppText.address),
              ),
            ),
            Icon(done ? Symbols.check_rounded : Symbols.content_copy_rounded),
          ],
        ),
      ),
    );
  }
}

class Services extends StatelessWidget {
  const Services({super.key, required this.links, required this.now, required this.window});
  final List<QuickLink> links;
  final int now;
  final WindowSize window;

  @override
  Widget build(BuildContext context) {
    // two in a row on a phone, unless the text is too large for it
    final columns = window == WindowSize.compact && MediaQuery.textScalerOf(context).scale(1) <= 1.3 ? 2 : 1;
    final rows = (links.length / columns).ceil();
    Widget row(int r) {
      final own = links.skip(r * columns).take(columns).toList();
      // large at the four corners of the whole list
      Radius at(bool corner) => Radius.circular(corner ? Corners.list : Corners.inner);
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gaps.segment,
          children: [
            for (final (i, s) in own.indexed)
              Expanded(
                child: _ServiceRow(
                  service: s,
                  now: now,
                  phone: window == WindowSize.compact,
                  corners: BorderRadius.only(
                    topLeft: at(r == 0 && i == 0),
                    topRight: at(r == 0 && i == own.length - 1),
                    bottomLeft: at(r == rows - 1 && i == 0),
                    bottomRight: at(r == rows - 1 && i == own.length - 1),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, window == WindowSize.medium ? 0 : 16, 16, 8),
          child: Semantics(container: true, header: true, child: Text(L.of(context).services, style: AppText.title)),
        ),
        FocusRingLayer(
          child: Blocks(gap: Gaps.segment, children: [for (var r = 0; r < rows; r++) row(r)]),
        ),
      ],
    );
  }
}

/// One service: the whole row opens it. A status line only when it is not
/// answering: when it works there is nothing to say.
class _ServiceRow extends StatelessWidget {
  const _ServiceRow({required this.service, required this.now, required this.phone, required this.corners});
  final QuickLink service;
  final int now;

  /// two in a row: less air, only the name
  final bool phone;
  final BorderRadius corners;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final c = context.colors;
    final s = service;
    final down = s.up != false
        ? null
        : s.downSince == null
        ? l.svcDown
        : l.svcDownFor(l.duration((now - s.downSince!) / 1000));
    return Pressable(
      onPressed: () => openUrl(s.url),
      link: true,
      color: c.surfaceContainer,
      corners: corners,
      hoverCorners: Corners.all(Corners.list),
      minSize: const Size(0, 56),
      padding: EdgeInsets.symmetric(horizontal: phone ? 12 : 16, vertical: 8),
      align: AlignmentDirectional.centerStart,
      tooltip: [s.url, if (s.app != null) l.svcApp(s.app!)].join('\n'),
      // "Open Jellyfin", not just the name, when read aloud
      label: [l.open, s.name, ?s.description, ?down].join(', '),
      child: Row(
        spacing: phone ? 12 : 16,
        children: [
          _ServiceIcon(service: s),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.name, style: AppText.name),
                if (down != null)
                  Text(down, style: AppText.smallStrong.copyWith(color: c.error))
                else if (s.description != null && !phone)
                  Text(
                    s.description!,
                    style: AppText.small.copyWith(color: c.onSurfaceVariant),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (!phone) const Icon(Symbols.open_in_new_rounded),
        ],
      ),
    );
  }
}

/// The service's own icon (fetched by the server, served same-origin), or a
/// circle with its initial while there is none or it does not load.
class _ServiceIcon extends StatelessWidget {
  const _ServiceIcon({required this.service});
  final QuickLink service;

  static const double _size = 40;

  Color? _color() {
    final h = service.color?.replaceFirst('#', '');
    if (h == null || h.length != 6) return null;
    final v = int.tryParse(h, radix: 16);
    return v == null ? null : Color(0xFF000000 | v);
  }

  @override
  Widget build(BuildContext context) {
    final tint = _color() ?? context.colors.primary;
    final letter = Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        service.name.isEmpty ? '?' : service.name[0].toUpperCase(),
        style: AppText.title.copyWith(color: inkOn(tint)),
        textScaler: TextScaler.noScaling,
      ),
    );
    final icon = service.icon;
    if (icon == null) return letter;
    return SizedBox.square(
      dimension: _size,
      child: ClipOval(
        child: ColoredBox(
          color: context.colors.surfaceContainerHighest,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Image.network(
              Uri.base.resolve(icon).toString(),
              width: 28,
              height: 28,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              // the letter takes the whole circle, not just the padded inside
              errorBuilder: (_, _, _) => OverflowBox(maxWidth: _size, maxHeight: _size, child: letter),
            ),
          ),
        ),
      ),
    );
  }
}
