// The shapes: the corners of blocks and rows, and the polygon that says how a
// device is connected.
import 'package:material_ui/material_ui.dart';

import '../data/model.dart';

/// Corner radii.
abstract final class Corners {
  /// between two parts of one list or group
  static const double inner = 4;

  /// between two choices of a connected group; a pressed device on the map
  static const double group = 8;

  /// a pressed button
  static const double pressed = 12;

  /// the ends of a list; a hovered row
  static const double list = 16;

  /// the chosen row or filter; a person's band
  static const double chosen = 20;

  /// blocks and lanes
  static const double block = 28;

  /// pills: half of the shorter side, whatever it is
  static const double full = 999;

  static BorderRadius all(double r) => BorderRadius.all(Radius.circular(r));
}

/// The corners of part [index] of [count] laid out along [axis]: [outer] at
/// the two ends of the run, [inner] between its parts.
BorderRadius segmentCorners(int index, int count, {Axis axis = Axis.vertical, double outer = Corners.list, double inner = Corners.inner}) {
  final first = Radius.circular(index == 0 ? outer : inner);
  final last = Radius.circular(index == count - 1 ? outer : inner);
  return axis == Axis.vertical ? BorderRadius.vertical(top: first, bottom: last) : BorderRadius.horizontal(left: first, right: last);
}

/// The shape of a link: round is fine, four lobes go through a relay, a burst
/// gets no reply, a rounded square is switched off.
RoundedPolygon statusPolygon(DeviceStatus s) => switch (s) {
  DeviceStatus.direct || DeviceStatus.online => MaterialShapes.circle,
  DeviceStatus.relay => MaterialShapes.cookie4Sided,
  DeviceStatus.oneWay => MaterialShapes.softBurst,
  DeviceStatus.offline || DeviceStatus.inactive => MaterialShapes.square,
};

/// The shape shown while the first data is on its way.
RoundedPolygon get loadingPolygon => MaterialShapes.cookie9Sided;
