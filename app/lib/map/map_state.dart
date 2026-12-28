// What the map shows and what the viewer does on it, kept while other pages
// are open.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/live.dart';
import '../data/status.dart';
import 'lanes.dart';

/// The devices in their lanes. A new snapshot in which nothing that shows has
/// changed gives an equal one, and the map does not hear of it.
final mapContentProvider = Provider<MapContent>((ref) {
  final net = ref.watch(networkProvider);
  return net == null
      ? const MapContent()
      : MapContent(
          hub: net.hub?.name,
          lanes: lanesOf(net.people, meId: net.me?.id),
        );
});

/// The data is old: Netmap or ZTNET does not answer.
final staleProvider = Provider<bool>((ref) => ref.watch(verdictProvider.select((v) => v.reason is Stale)));

class PickedDevice extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String? id) => state = id;
}

/// The device the arrows are at (null = none).
final selectedDeviceProvider = NotifierProvider<PickedDevice, String?>(PickedDevice.new);

/// The device open beside the map (null = none).
final openDeviceProvider = NotifierProvider<PickedDevice, String?>(PickedDevice.new);

/// Narrow windows: every device as a small shape, without names.
class ShowDots extends Notifier<bool> {
  @override
  bool build() => false;
  void toggle() => state = !state;
}

final showDotsProvider = NotifierProvider<ShowDots, bool>(ShowDots.new);
