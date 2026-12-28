// Where everything goes on the map. Pure: the same devices in the same room
// always land in the same places, so a live update never reshuffles them.
//
// One lane for each state, in the order of DeviceStatus, joined to the hub by
// a line. In a lane each person's devices sit together, yours first; two or
// more are on a band with their owner's name. In a wide window the map is laid
// out again for its room instead of being drawn smaller: it takes the largest
// step that fits.
import 'dart:math' as math;
import 'dart:ui';

import '../data/model.dart';

/// A device as the map shows it. Two are equal when they look the same, so a
/// new latency or a new packet count changes nothing here.
class MapDevice {
  const MapDevice(this.device, {this.you = false});
  final Device device;

  /// the viewer's own
  final bool you;

  String get id => device.id;
  String get name => device.name;
  DeviceStatus get status => device.status;

  // (its owner and its type come from its name)
  @override
  bool operator ==(Object other) =>
      other is MapDevice && other.id == id && other.name == name && other.status == status && other.you == you;

  @override
  int get hashCode => Object.hash(id, name, status, you);
}

/// One person's devices in one lane.
class Group {
  const Group({required this.owner, required this.label, required this.mine, required this.devices});
  final String owner;
  final String label;

  /// the viewer's
  final bool mine;
  final List<MapDevice> devices;

  /// on a band, under the owner's name
  bool get banded => devices.length > 1;

  @override
  bool operator ==(Object other) =>
      other is Group && other.owner == owner && other.label == label && other.mine == mine && _same(other.devices, devices);

  @override
  int get hashCode => Object.hash(owner, label, mine, Object.hashAll(devices));
}

class Lane {
  const Lane(this.status, this.groups);
  final DeviceStatus status;
  final List<Group> groups;

  int get count => groups.fold(0, (n, g) => n + g.devices.length);
  bool get hasBands => groups.any((g) => g.banded);
  Iterable<MapDevice> get devices => groups.expand((g) => g.devices);

  @override
  bool operator ==(Object other) => other is Lane && other.status == status && _same(other.groups, groups);

  @override
  int get hashCode => Object.hash(status, Object.hashAll(groups));
}

/// All that the map shows. Equal = nothing to lay out again.
class MapContent {
  const MapContent({this.hub, this.lanes = const []});

  /// the hub's name
  final String? hub;
  final List<Lane> lanes;

  @override
  bool operator ==(Object other) => other is MapContent && other.hub == hub && _same(other.lanes, lanes);

  @override
  int get hashCode => Object.hash(hub, Object.hashAll(lanes));
}

bool _same(List<Object> a, List<Object> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// [people] in lanes; the order inside a lane is theirs (you, then who has
/// more devices, then by name).
List<Lane> lanesOf(List<Person> people, {String? meId}) {
  final myOwner = people.where((p) => p.devices.any((d) => d.id == meId)).firstOrNull?.key;
  final lanes = <Lane>[];
  for (final status in DeviceStatus.values) {
    final groups = <Group>[];
    for (final p in people) {
      final devices = [
        for (final d in p.devices)
          if (d.status == status) MapDevice(d, you: d.id == meId),
      ];
      if (devices.isNotEmpty) groups.add(Group(owner: p.key, label: p.label, mine: p.key == myOwner, devices: devices));
    }
    if (groups.isNotEmpty) lanes.add(Lane(status, groups));
  }
  return lanes;
}

/// The sizes of one step. The wide ones go from the largest to the smallest;
/// [named] and [compact], with [narrowDots], are for windows under 1080.
enum LaneStep {
  dx(80, 152, font: 16),
  d0(64, 126, font: 15),
  d1(56, 120, font: 14),
  d2(48, 108, font: 13),
  d3(40, 96, font: 12, tight: true, body: Size(8, 4), gap: Size(4, 2)),
  d4(32, 88, font: 12, tight: true, body: Size(8, 4), gap: Size(4, 2), smallHead: true),
  mini(40, 50, body: Size(12, 4)),
  dots(24, 36, body: Size(12, 4), icons: false, smallHead: true),

  named(48, 102, font: 13),
  compact(48, 104, font: 13, body: Size(4, 8), gap: Size(0, 4)),
  narrowDots(28, 48, body: Size(8, 4), gap: Size.zero, air: 10, icons: false, smallHead: true);

  const LaneStep(
    this.shape,
    this.cell, {
    this.font = 0,
    this.tight = false,
    this.body = const Size(8, 8),
    this.gap = const Size(4, 4),
    this.air = 5,
    this.icons = true,
    this.smallHead = false,
  });

  /// the size of a device's shape, and the width it has with its name
  final double shape;
  final double cell;

  /// size of the name, 0 when it is not drawn; its lines are 3 taller
  final double font;

  /// less air around a shape and its name
  final bool tight;

  /// around the devices of a lane, and between them
  final Size body;
  final Size gap;

  /// over and under a shape without a name
  final double air;

  /// the type of the device is drawn in its shape
  final bool icons;

  /// the count of the lane is smaller too
  final bool smallHead;

  bool get names => font > 0;
  double get above => !names
      ? air
      : tight
      ? 4
      : 8;
  double get below => !names
      ? air
      : tight
      ? 4
      : 6;
  double get between => tight ? 2 : 4;

  /// beside the name
  double get side => tight ? 2 : 4;
}

/// How much room text takes: the layout does not measure it itself.
class TextRoom {
  const TextRoom({this.scale = 1, required this.lines});

  /// how much larger than usual the viewer wants it
  final double scale;

  /// the lines a device's name takes, [LaneStep.font] large, in [width];
  /// [maxLines] of them are drawn
  final int Function(MapDevice device, LaneStep step, double width) lines;

  static const int maxLines = 4;
}

/// A device: its place, and its shape inside it.
class CellBox {
  const CellBox(this.device, this.rect, this.step, {required this.group, this.fullName = true, this.scale = 1});
  final MapDevice device;
  final Rect rect;
  final LaneStep step;
  final Group group;

  /// its name can be read whole on the map
  final bool fullName;

  /// how much smaller than its [step] it is drawn: see [layoutWide]
  final double scale;

  Offset get shapeCentre => Offset(rect.center.dx, rect.top + (step.above + step.shape / 2) * scale);
}

class BandBox {
  const BandBox(this.group, this.status, this.rect, this.step);
  final Group group;
  final DeviceStatus status;
  final Rect rect;
  final LaneStep step;
}

class LaneBox {
  const LaneBox(this.lane, this.step, {required this.head, required this.body, required this.start, required this.end, this.tall = false});
  final Lane lane;
  final LaneStep step;
  final Rect head;
  final Rect body;

  /// the line from the hub
  final Offset start;
  final Offset end;

  /// too tall for its count to stay in the middle
  final bool tall;

  Rect get rect => head.expandToInclude(body);
}

class MapLayout {
  const MapLayout({required this.size, required this.hub, required this.lanes, required this.bands, required this.cells, this.wide = true});

  final Size size;

  /// the ball; its name goes under it, or beside it in a narrow window
  final Rect hub;
  final List<LaneBox> lanes;
  final List<BandBox> bands;

  /// in reading order
  final List<CellBox> cells;

  /// the lanes are beside the hub, not under it
  final bool wide;

  CellBox? cell(String? id) => cells.where((c) => c.device.id == id).firstOrNull;

  /// The device an arrow leads to: the nearest one towards [direction] (within
  /// about 60 degrees), or the first when none is current.
  CellBox? next(String? from, Offset direction) {
    final at = cell(from);
    if (at == null) return cells.firstOrNull;
    CellBox? best;
    var least = double.infinity;
    for (final c in cells) {
      final v = c.shapeCentre - at.shapeCentre;
      final along = v.dx * direction.dx + v.dy * direction.dy;
      final across = (v.dx * direction.dy - v.dy * direction.dx).abs();
      if (along <= 1 || across > along * 1.8 || along + across * 2 >= least) continue;
      least = along + across * 2;
      best = c;
    }
    return best;
  }

  /// On the way from [from] to this one. A device keeps its own size and moves
  /// by its shape; a lane and a band change place and size. What was not there
  /// before is in its place at once.
  MapLayout lerpFrom(MapLayout from, double t) {
    if (t == 1) return this;
    final lanesBefore = {for (final l in from.lanes) l.lane.status: l};
    final bandsBefore = {for (final b in from.bands) (b.status, b.group.owner): b.rect};
    final cellsBefore = {for (final c in from.cells) c.device.id: c.shapeCentre};
    Rect rect(Rect? a, Rect b) => a == null ? b : Rect.lerp(a, b, t)!;
    return MapLayout(
      size: size,
      wide: wide,
      hub: rect(from.hub, hub),
      lanes: [
        for (final l in lanes)
          if (lanesBefore[l.lane.status] case final before?)
            LaneBox(
              l.lane,
              l.step,
              tall: l.tall,
              head: rect(before.head, l.head),
              body: rect(before.body, l.body),
              start: Offset.lerp(before.start, l.start, t)!,
              end: Offset.lerp(before.end, l.end, t)!,
            )
          else
            l,
      ],
      bands: [for (final b in bands) BandBox(b.group, b.status, rect(bandsBefore[(b.status, b.group.owner)], b.rect), b.step)],
      cells: [
        for (final c in cells)
          CellBox(
            c.device,
            c.rect.shift(((cellsBefore[c.device.id] ?? c.shapeCentre) - c.shapeCentre) * (1 - t)),
            c.step,
            group: c.group,
            fullName: c.fullName,
            scale: c.scale,
          ),
      ],
    );
  }
}

// ---------- the devices of one lane ----------

const double _laneGap = 8;
const double _headGap = 2;
const double _headWidth = 136;
const double _leastLane = 72;

/// the owner's name on a band: 4 px and a line of 16
double _bandTitle(Lane lane, LaneStep step, TextRoom text) => lane.hasBands && step.names ? 4 + 16 * text.scale : 0;

/// a lane's devices from the top left corner of its body
typedef _Flow = ({Size size, List<(Group, Rect)> groups, List<(MapDevice, Group, Rect, {bool fullName})> cells});

/// The groups in rows as wide as [room]: one that does not fit what is left of
/// a row starts the next, and only a group wider than a row is broken.
_Flow _flow(Lane lane, LaneStep step, double room, TextRoom text) {
  final inner = math.max(1.0, room - 2 * step.body.width);
  final cell = math.min(step.names ? step.cell * text.scale : step.cell, inner);
  final title = _bandTitle(lane, step, text);
  int linesOf(MapDevice d) => text.lines(d, step, cell - 2 * step.side);
  double height(Iterable<MapDevice> devices) {
    if (!step.names) return step.shape + 2 * step.air;
    final lines = math.min(TextRoom.maxLines, devices.fold(1, (n, d) => math.max(n, linesOf(d))));
    return step.above + step.shape + step.between + lines * (step.font + 3) * text.scale + step.below;
  }

  // (a hundredth of a pixel: sums of widths are not exact)
  final perRow = math.max(1, ((inner + .01) / cell).floor());
  final rows = <List<(Group, double x, List<List<MapDevice>>)>>[];
  var x = 0.0;
  for (final g in lane.groups) {
    final width = math.min(g.devices.length, perRow) * cell;
    if (rows.isEmpty || x + width > inner + .01) {
      rows.add([]);
      x = 0;
    }
    rows.last.add((g, x, [for (var i = 0; i < g.devices.length; i += perRow) g.devices.skip(i).take(perRow).toList()]));
    x += width + step.gap.width;
  }

  final groups = <(Group, Rect)>[];
  final cells = <(MapDevice, Group, Rect, {bool fullName})>[];
  var y = step.body.height, right = 0.0;
  for (final (i, row) in rows.indexed) {
    if (i > 0) y += step.gap.height;
    final heights = [
      for (final (_, _, lines) in row) [for (final line in lines) height(line)],
    ];
    final tallest = heights.fold(0.0, (h, own) => math.max(h, own.fold(title, (a, b) => a + b)));
    for (final (k, (g, x, lines)) in row.indexed) {
      final left = step.body.width + x;
      groups.add((g, Rect.fromLTWH(left, y, lines.first.length * cell, tallest)));
      right = math.max(right, left + lines.first.length * cell);
      var top = y + title;
      for (final (j, line) in lines.indexed) {
        // one line of devices is as tall as its row
        final h = lines.length == 1 ? tallest - title : heights[k][j];
        for (final (c, d) in line.indexed) {
          final whole = step.names && linesOf(d) <= TextRoom.maxLines;
          cells.add((d, g, Rect.fromLTWH(left + c * cell, top, cell, h), fullName: whole));
        }
        top += h;
      }
    }
    y += tallest;
  }
  return (size: Size(right + step.body.width, y + step.body.height), groups: groups, cells: cells);
}

/// the count and the word, beside the devices
double _headHeight(LaneStep step, TextRoom text) => step.smallHead ? 16 + 50 * text.scale : 24 + 62 * text.scale;

/// the least a lane can be: its head
double _leastHeight(LaneStep step, TextRoom text) => math.max(_leastLane, _headHeight(step, text));

double _laneHeight(_Flow flow, LaneStep step, TextRoom text) => math.max(_leastHeight(step, text), flow.size.height);

/// [_flow] in a room as wide as [room] when it is drawn [scale] times its size.
_Flow _smaller(Lane lane, LaneStep step, double room, TextRoom text, double scale) {
  final f = _flow(lane, step, room / scale, text);
  Rect small(Rect r) => (r.topLeft * scale) & (r.size * scale);
  return (
    size: f.size * scale,
    groups: [for (final (g, r) in f.groups) (g, small(r))],
    cells: [for (final (d, g, r, :fullName) in f.cells) (d, g, small(r), fullName: fullName)],
  );
}

/// Puts lanes one under the other and collects what is in them.
class _Builder {
  final lanes = <LaneBox>[];
  final bands = <BandBox>[];
  final cells = <CellBox>[];

  void add(LaneBox box, _Flow flow, {double scale = 1}) {
    lanes.add(box);
    // what is left over is shared above and below the devices
    final at = box.body.topLeft + Offset(0, (box.body.height - flow.size.height) / 2);
    for (final (g, r) in flow.groups) {
      if (g.banded) bands.add(BandBox(g, box.lane.status, r.shift(at), box.step));
    }
    for (final (d, g, r, :fullName) in flow.cells) {
      cells.add(CellBox(d, r.shift(at), box.step, group: g, fullName: fullName, scale: scale));
    }
  }
}

// ---------- wide windows ----------

const double hubSize = 96;
const double _hubWidth = 104;
const double _hubToLanes = 64;

const _quiet = [DeviceStatus.inactive, DeviceStatus.offline, DeviceStatus.direct, DeviceStatus.online];

/// Names go first where they matter least: Inactive, Offline, Direct and
/// Online. Relay and No reply keep them to the end.
LaneStep Function(DeviceStatus) _split(LaneStep named, int quiet, [LaneStep rest = LaneStep.mini]) {
  final without = _quiet.take(quiet).toSet();
  return (s) => without.contains(s) ? rest : named;
}

final List<LaneStep Function(DeviceStatus)> _steps = [
  for (final step in [LaneStep.dx, LaneStep.d0, LaneStep.d1, LaneStep.d2, LaneStep.d3, LaneStep.d4]) (_) => step,
  _split(LaneStep.d3, 1),
  _split(LaneStep.d4, 1),
  _split(LaneStep.d3, 2),
  _split(LaneStep.d4, 2),
  _split(LaneStep.d2, 4),
  _split(LaneStep.d4, 4),
  _split(LaneStep.d4, 4, LaneStep.dots),
  (_) => LaneStep.mini,
  (_) => LaneStep.dots,
];

/// the smallest a dot is drawn, for its 24
const double _leastDot = .3;

/// The map beside the pane. As wide as [area]. When not even the smallest step
/// fits, only the devices are drawn smaller: the words of the hub and of the
/// lanes stay as they are. It is taller than [area] only when the heads of the
/// lanes alone are: then all of it is drawn smaller ([homeScale]).
/// [hubName] is the height of the hub's name.
MapLayout layoutWide(List<Lane> lanes, Size area, TextRoom text, {double hubName = 20}) {
  const left = _hubWidth + _hubToLanes;
  final room = math.max(0.0, area.width - left);
  final head = math.min(_headWidth * text.scale, room / 2);
  final body = room - head - _headGap;
  final gaps = _laneGap * math.max(0, lanes.length - 1);

  List<_Flow> flows(LaneStep Function(DeviceStatus) step, TextRoom text) => [for (final l in lanes) _flow(l, step(l.status), body, text)];
  double total(LaneStep Function(DeviceStatus) step, List<_Flow> flows) =>
      [for (final (i, l) in lanes.indexed) _laneHeight(flows[i], step(l.status), text)].fold(gaps, (a, b) => a + b);

  // with every name on one line: what is too tall like this is too tall
  final least = TextRoom(scale: text.scale, lines: (_, _, _) => 1);
  var step = _steps.last;
  for (final s in _steps) {
    if (total(s, flows(s, least)) <= area.height && total(s, flows(s, text)) <= area.height) {
      step = s;
      break;
    }
  }
  var chosen = flows(step, text);
  var content = total(step, chosen);
  var scale = 1.0;
  final heads = lanes.fold(gaps, (h, l) => h + _leastHeight(step(l.status), text));
  while (content > math.max(area.height, heads) && scale > _leastDot) {
    scale = math.max(_leastDot, scale - .02);
    chosen = [for (final l in lanes) _smaller(l, step(l.status), body, text, scale)];
    content = total(step, chosen);
  }
  final share = lanes.isEmpty ? 0.0 : math.min(56.0, math.max(0, area.height - content) / lanes.length);
  final height = [content + share * lanes.length, hubSize + 8 + hubName, 140.0].reduce(math.max);

  final hub = Rect.fromLTWH((_hubWidth - hubSize) / 2, (height - hubSize - 8 - hubName) / 2, hubSize, hubSize);
  final out = _Builder();
  var y = (height - content - share * lanes.length) / 2;
  for (final (i, l) in lanes.indexed) {
    final s = step(l.status);
    final h = _laneHeight(chosen[i], s, text) + share;
    final headRect = Rect.fromLTWH(left, y, head, h);
    // the lines leave the hub like an open hand
    final angle = lanes.length == 1 ? 0.0 : (i / (lanes.length - 1) - .5) * 1.7;
    out.add(
      LaneBox(
        l,
        s,
        head: headRect,
        body: Rect.fromLTWH(headRect.right + _headGap, y, chosen[i].size.width, h),
        start: hub.center + Offset.fromDirection(angle, 54),
        end: headRect.centerLeft - const Offset(6, 0),
      ),
      chosen[i],
      scale: scale,
    );
    y += h + _laneGap;
  }
  return MapLayout(size: Size(area.width, height), hub: hub, lanes: out.lanes, bands: out.bands, cells: out.cells);
}

/// How much smaller the map is drawn to be all in [area].
double homeScale(MapLayout layout, Size area) => layout.size.height <= 0 ? 1 : math.min(1, area.height / layout.size.height);

// ---------- windows under 1080 ----------

/// the ball in the row over the lanes
const double hubSizeNarrow = 56;
const double _lanesLeft = 32;
const double _tallFrom = 240;

/// over the count of a lane taller than that
const double tallHeadTop = 20;

/// The hub over its lanes, for a page that scrolls. [phone]: the head of a
/// lane is over its devices. [dots]: small shapes without names.
MapLayout layoutNarrow(List<Lane> lanes, double width, TextRoom text, {required bool phone, bool dots = false}) {
  final step = dots
      ? LaneStep.narrowDots
      : phone
      ? LaneStep.compact
      : LaneStep.named;
  const hub = Rect.fromLTWH(0, 0, hubSizeNarrow, hubSizeNarrow);
  final room = math.max(0.0, width - _lanesLeft);
  final out = _Builder();
  var y = hubSizeNarrow + 24;
  for (final l in lanes) {
    final Rect head, body;
    final _Flow flow;
    var count = 0.0;
    var tall = false;
    if (phone) {
      flow = _flow(l, step, room, text);
      head = Rect.fromLTWH(_lanesLeft, y, room, 16 + 32 * text.scale);
      body = Rect.fromLTWH(_lanesLeft, head.bottom + _headGap, room, math.max(flow.size.height, _leastLane - head.height - _headGap));
      count = head.center.dy;
    } else {
      final headWidth = math.min(_headWidth * text.scale, room / 2);
      flow = _flow(l, step, room - headWidth - _headGap, text);
      final h = _laneHeight(flow, step, text);
      tall = h > _tallFrom;
      head = Rect.fromLTWH(_lanesLeft, y, headWidth, h);
      body = Rect.fromLTWH(head.right + _headGap, y, flow.size.width, h);
      // the line of the count, over the word
      final line = (step.smallHead ? 32 : 44) * text.scale;
      count = tall ? y + tallHeadTop + line / 2 : head.center.dy - 9 * text.scale;
    }
    out.add(
      LaneBox(l, step, head: head, body: body, tall: tall, start: Offset(12, hub.bottom + 6), end: Offset(_lanesLeft - 6, count)),
      flow,
    );
    y = out.lanes.last.rect.bottom + _laneGap;
  }
  return MapLayout(
    size: Size(width, lanes.isEmpty ? hubSizeNarrow : y - _laneGap),
    hub: hub,
    lanes: out.lanes,
    bands: out.bands,
    cells: out.cells,
    wide: false,
  );
}
