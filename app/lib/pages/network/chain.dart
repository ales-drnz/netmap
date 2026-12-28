// Configured (ZTNET), received (the hub's ZeroTier), applied (allowed on the
// hub): whether what is set up reaches the network.
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/api.dart' as api;
import '../../l10n/app_localizations.dart';
import '../../theme/theme.dart';
import '../../widgets/section.dart';
import '../../widgets/segmented_list.dart';
import '../../widgets/tone_block.dart';

enum ChainKind { dns, route, addresses }

enum ChainStatus { applied, notApplied, notAllowed }

/// One thing that is configured, and what became of it on the hub.
@immutable
class ChainItem {
  const ChainItem(this.kind, {this.configured, this.received, this.status});
  final ChainKind kind;

  /// null = none
  final String? configured;

  /// null = not received
  final String? received;

  /// null when the hub cannot be asked
  final ChainStatus? status;

  bool get known => status != null;

  /// nothing is configured and nothing arrived: a network without a DNS.
  /// An address must always arrive.
  bool get unused => configured == null && received == null && kind != ChainKind.addresses;

  /// what the hub has is worth a line: nothing, or something else
  bool get differs => known && received != configured || missing;
  bool get missing => known && received == null && !unused;

  /// The hub's own address never equals the pool it comes from: that is a
  /// fault only when none has arrived.
  bool get receivedFault => differs && (kind != ChainKind.addresses || missing);

  bool get fault => receivedFault || known && !unused && status != ChainStatus.applied;
}

List<ChainItem> chainOf(api.NetConfig? cfg, api.ZtLocalNetwork? local) {
  String dns(api.Dns d) => [?d.domain, if (d.servers.isNotEmpty) d.servers.join(', ')].join('\n');
  ChainStatus? status({required bool received, required bool allowed}) => local == null
      ? null
      : !received
      ? ChainStatus.notApplied
      : allowed
      ? ChainStatus.applied
      : ChainStatus.notAllowed;
  final managed = local?.allowManaged != false;
  final pools = cfg?.pools ?? const [], addresses = local?.addresses ?? const [];

  return [
    ChainItem(
      ChainKind.dns,
      configured: cfg?.dns == null ? null : dns(cfg!.dns!),
      received: local?.dns == null ? null : dns(local!.dns!),
      status: status(received: local?.dns != null, allowed: local?.allowDNS == true),
    ),
    for (final r in cfg?.routes ?? const <api.Route>[])
      () {
        final text = r.via == null ? r.target : '${r.target} → ${r.via}';
        final got = local?.routes.any((x) => x.target == r.target && x.via == r.via) ?? false;
        return ChainItem(
          ChainKind.route,
          configured: text,
          received: got ? text : null,
          status: status(received: got, allowed: managed),
        );
      }(),
    ChainItem(
      ChainKind.addresses,
      configured: pools.isEmpty ? null : [for (final p in pools) '${p.start} – ${p.end}'].join('\n'),
      received: addresses.isEmpty ? null : addresses.join(', '),
      status: status(received: addresses.isNotEmpty, allowed: managed),
    ),
  ];
}

class ChainSection extends StatelessWidget {
  const ChainSection({super.key, required this.items, required this.hubName});
  final List<ChainItem> items;
  final String hubName;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l.netChain, first: true),
        SegmentedList(
          children: [
            for (final (i, item) in items.indexed) ChainRow(item, hubName: hubName, repeated: i > 0 && items[i - 1].kind == item.kind),
          ],
        ),
        // the service answers, but not about this network
        if (!items.first.known)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(l.netNoLocal, style: AppText.small.copyWith(color: context.dim)),
          ),
      ],
    );
  }
}

/// In a [SegmentedList].
class ChainRow extends StatelessWidget {
  const ChainRow(this.item, {super.key, required this.hubName, this.repeated = false});
  final ChainItem item;
  final String hubName;

  /// of the same kind as the row before: its name is only read out
  final bool repeated;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final stacked = WindowSize.of(context) == WindowSize.compact || scale > 1.3;
    final tone = context.links.oneWay;
    final kind = switch (item.kind) {
      ChainKind.dns => l.netDns,
      ChainKind.route => l.netRoutes,
      ChainKind.addresses => l.netAddresses,
    };
    final name = repeated ? null : Text(kind, style: AppText.label);
    final Widget content;
    if (stacked) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [?name, _Value(item), if (item.known && !item.unused) _Status(item, hubName)],
      );
    } else {
      content = Row(
        spacing: Gaps.row,
        children: [
          SizedBox(width: 104 * scale, child: name),
          Flexible(flex: 3, child: SizedBox(width: 320, child: _Value(item))),
          Expanded(flex: 2, child: item.known && !item.unused ? _Status(item, hubName) : const SizedBox()),
        ],
      );
    }
    return Segment(
      color: item.fault ? tone.container : null,
      foreground: item.fault ? tone.onContainer : null,
      padding: stacked ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12) : const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Semantics(label: repeated ? kind : null, child: content),
    );
  }
}

/// What is configured and, when it differs, what the hub received.
class _Value extends StatelessWidget {
  const _Value(this.item);
  final ChainItem item;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final got = item.received;
    final line = Text(
      got == null ? l.netNotReceived : l.netReceivedValue(got.replaceAll('\n', ', ')),
      style: (got == null ? AppText.body : AppText.monoBody).copyWith(color: context.dim),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.configured ?? l.netNone, style: item.configured == null ? AppText.body : AppText.monoBody),
        if (item.receivedFault)
          Row(
            spacing: 4,
            children: [
              const Icon(Symbols.cancel_rounded, size: 16, fill: 1),
              Flexible(child: line),
            ],
          )
        else if (item.differs)
          line,
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.item, this.hubName);
  final ChainItem item;
  final String hubName;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final applied = item.status == ChainStatus.applied;
    return Row(
      spacing: 8,
      children: [
        Icon(
          applied ? Symbols.check_circle_rounded : Symbols.cancel_rounded,
          fill: 1,
          color: item.fault ? null : context.links.direct.mark,
        ),
        Flexible(
          child: Text(switch (item.status!) {
            ChainStatus.applied => l.netApplied(hubName),
            ChainStatus.notApplied => l.netNotApplied,
            ChainStatus.notAllowed => l.netConsentOff,
          }, style: AppText.choice),
        ),
      ],
    );
  }
}
