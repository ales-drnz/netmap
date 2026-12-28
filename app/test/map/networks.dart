// The two networks the map was designed on: 13 devices, and about 80 (78).
import 'package:netmap/data/api.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/map/lanes.dart';

import '../data/helpers.dart' as h;

const _day = 86400000;

NetNode _node(String name, DeviceStatus s, int now) => h.node(
  name: name,
  online: s.index < DeviceStatus.offline.index,
  relayed: s == DeviceStatus.relay,
  halfOpen: s == DeviceStatus.oneWay,
  link: s == DeviceStatus.online ? null : Link.wan,
  lastSeen: s == DeviceStatus.inactive ? now - 20 * _day : now - 3600000,
);

const _small = {
  'alice-pc': DeviceStatus.direct,
  'carol-workstation-rendering-studio': DeviceStatus.direct,
  'bob-phone': DeviceStatus.direct,
  'PC-Dave': DeviceStatus.direct,
  'LAPTOP-Erin': DeviceStatus.direct,
  'alice-phone': DeviceStatus.relay,
  'frank-console': DeviceStatus.relay,
  'carol-pc': DeviceStatus.oneWay,
  'alice-laptop': DeviceStatus.offline,
  'carol2-pc': DeviceStatus.offline,
  'bob-tablet': DeviceStatus.offline,
  'home-tv': DeviceStatus.offline,
  'lab-pi': DeviceStatus.inactive,
};

/// 13 devices; [set] changes how some are connected
List<NetNode> smallNetwork({Map<String, DeviceStatus> set = const {}, int? now}) => [
  h.node(name: 'nas', hub: true),
  for (final e in {..._small, ...set}.entries) _node(e.key, e.value, now ?? h.now),
];

/// the small network and 65 devices more
List<NetNode> bigNetwork({Map<String, DeviceStatus> set = const {}, int? now}) {
  const people =
      'gina hugo ines jack kira liam mona nico olga paul quin rosa sven tara ugo vera walt yara zoe adam bea cleo dino elsa finn greta';
  const types = ['pc', 'phone', 'laptop', 'tablet', 'tv'];
  final more = <String, DeviceStatus>{};
  for (final (p, person) in people.split(' ').indexed) {
    for (var d = 0; d < 1 + (p * 7) % 4; d++) {
      final k = (p * 3 + d * 2) % 11;
      more['$person-${types[(p + d) % 5]}'] = switch (k) {
        0 || 8 => DeviceStatus.offline,
        5 => DeviceStatus.inactive,
        3 => DeviceStatus.relay,
        7 when p.isEven => DeviceStatus.oneWay,
        _ => DeviceStatus.direct,
      };
    }
  }
  return smallNetwork(set: {...more, ...set}, now: now);
}

/// as the server sends it, seen from alice-phone
LiveState liveOf(List<NetNode> nodes, {required int now, bool offline = false}) => LiveState(
  snap: h.snap(nodes: nodes, updatedAt: now),
  me: const WhoAmI(ip: '10.0.0.1', name: 'alice-phone'),
  offline: offline,
  receivedAt: now,
);

List<Lane> lanesIn(List<NetNode> nodes, {String me = 'alice-phone'}) {
  final devices = [
    for (final n in nodes)
      if (!n.hub) toDevice(n, h.now),
  ];
  return lanesOf(groupPeople(devices, devices.where((d) => d.id == me).firstOrNull?.owner), meId: me);
}
