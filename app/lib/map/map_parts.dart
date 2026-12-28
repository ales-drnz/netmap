// What the map is made of: a device, a person's band, the head of a lane, the
// hub. Their places come from lanes.dart.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/words.dart';
import '../data/model.dart';
import '../theme/theme.dart';
import '../widgets/link_shape.dart';
import '../widgets/pressable.dart';
import '../widgets/shape_travel.dart';
import '../widgets/tone_block.dart';
import 'lanes.dart';
import 'map_state.dart';

TextStyle _sized(TextStyle style, double size, double line) => style.copyWith(fontSize: size, height: line / size);

TextStyle _nameStyle(LaneStep step, double weight) => _sized(
  AppText.body.weight(weight),
  step.font,
  step.font + 3,
).copyWith(fontVariations: [FontVariation.weight(weight), const FontVariation.width(100), FontVariation.opticalSize(step.font)]);

/// Measures names as [MapCell] draws them, each one once.
class NameRoom {
  NameRoom(this.scaler);
  final TextScaler scaler;
  final _lines = <(String, bool, double, double), int>{};

  late final TextRoom room = TextRoom(
    scale: scaler.scale(14) / 14,
    lines: (d, step, width) => _lines[(d.name, d.you, step.font, width)] ??= _count(
      d.name,
      // an open device is bolder: its name must not take another line then
      _nameStyle(step, d.you ? MapCell.youWeight : MapCell.openWeight),
      width,
    ),
  );

  int _count(String text, TextStyle style, double width) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: width);
    final lines = painter.computeLineMetrics().length;
    painter.dispose();
    return lines;
  }

  double hubName(String text, double width) =>
      _count(text, HubMark.nameStyle, width).clamp(1, HubMark.maxLines) *
      scaler.scale(HubMark.nameStyle.fontSize!) *
      HubMark.nameStyle.height!;
}

/// A device: its shape, its name when there is room for it.
class MapCell extends ConsumerStatefulWidget {
  const MapCell({super.key, required this.box, required this.onOpen, this.nodes});
  final CellBox box;
  final void Function(String id) onOpen;

  /// Where the focus of each device is found by its id. The map is then one
  /// stop for Tab, and the arrows move inside it.
  final Map<String, FocusNode>? nodes;

  static const double weight = 540;
  static const double openWeight = 700;
  static const double youWeight = 800;

  @override
  ConsumerState<MapCell> createState() => _MapCellState();
}

class _MapCellState extends ConsumerState<MapCell> {
  FocusNode? _focus;
  late BuildContext _shape;

  @override
  void initState() {
    super.initState();
    final d = widget.box.device;
    if (widget.nodes case final nodes?) nodes[d.id] = _focus = FocusNode(debugLabel: d.name, skipTraversal: true);
  }

  @override
  void dispose() {
    widget.nodes?.remove(widget.box.device.id);
    _focus?.dispose();
    super.dispose();
  }

  void _open() {
    final id = widget.box.device.id;
    if (_shape.mounted) departShape(_shape, id);
    widget.onOpen(id);
  }

  @override
  Widget build(BuildContext context) {
    final CellBox(:device, :step, :group, :fullName, :scale) = widget.box;
    final c = context.colors;
    // beside the map only: in a narrow window a device is a page of its own
    final open = widget.nodes != null && ref.watch(openDeviceProvider.select((id) => id == device.id));
    final yours = group.banded && group.mine && !open;
    final cell = Pressable(
      onPressed: _open,
      focusNode: _focus,
      color: open ? c.surface : const Color(0x00000000),
      foreground: yours ? c.onSecondaryContainer : c.onSurface,
      corners: Corners.all(open ? Corners.chosen : Corners.list),
      pressedCorners: open ? null : Corners.all(Corners.group),
      align: null,
      selected: open ? true : null,
      label: L.of(context).deviceLabel(device.device, you: device.you),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: Corners.all(Corners.chosen),
          border: open ? Border.all(color: c.primary, width: 3) : null,
        ),
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minWidth: 0,
          minHeight: 0,
          maxHeight: double.infinity,
          child: Padding(
            padding: EdgeInsets.fromLTRB(step.side, step.above * scale, step.side, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: step.between,
              children: [
                Builder(
                  builder: (context) {
                    _shape = context;
                    return LinkShape(
                      status: device.status,
                      size: step.shape * scale,
                      icon: step.icons ? deviceIcon(device.device.type) : null,
                      you: device.you,
                    );
                  },
                ),
                if (step.names)
                  Text(
                    device.name,
                    textAlign: TextAlign.center,
                    maxLines: TextRoom.maxLines,
                    overflow: TextOverflow.ellipsis,
                    style: _nameStyle(
                      step,
                      device.you
                          ? MapCell.youWeight
                          : open
                          ? MapCell.openWeight
                          : MapCell.weight,
                    ).copyWith(color: device.status == DeviceStatus.inactive && !open && !yours ? c.onSurfaceVariant : null),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return fullName ? cell : Tooltip(message: device.name, showOnFocus: true, excludeFromSemantics: true, child: cell);
  }
}

/// Two or more devices of one person. (Each device says whose it is.)
class PersonBand extends StatelessWidget {
  const PersonBand({super.key, required this.box});
  final BandBox box;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mine = box.group.mine;
    return ExcludeSemantics(
      child: ToneBlock(
        color: mine ? c.secondaryContainer : c.surfaceContainerHigh,
        foreground: mine ? c.onSecondaryContainer : null,
        corners: Corners.all(Corners.chosen),
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 0),
        child: box.step.names
            ? Text(mine ? L.of(context).you : box.group.label, style: AppText.tinyStrong, maxLines: 1, overflow: TextOverflow.ellipsis)
            : const SizedBox.expand(),
      ),
    );
  }
}

/// How many devices are in a state, and its word: the legend of the map.
class LaneHead extends StatelessWidget {
  const LaneHead({super.key, required this.box, required this.phone});
  final LaneBox box;

  /// over the devices, and not beside them
  final bool phone;

  static const corners = BorderRadius.horizontal(left: Radius.circular(Corners.block), right: Radius.circular(Corners.inner));
  static const cornersPhone = BorderRadius.vertical(top: Radius.circular(Corners.chosen), bottom: Radius.circular(Corners.inner));

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final lane = box.lane;
    final tone = context.links.of(lane.status);
    final word = l.status(lane.status);
    Widget fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: child);
    Text count(TextStyle style) => Text('${lane.count}', style: style);
    final shape = LinkShape(status: lane.status, size: 32, icon: statusIcon(lane.status));

    return Semantics(
      container: true,
      header: true,
      label: '$word: ${lane.count}',
      excludeSemantics: true,
      child: ToneBlock(
        color: tone.container,
        foreground: tone.onContainer,
        corners: phone ? cornersPhone : corners,
        child: phone
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  spacing: 12,
                  children: [
                    shape,
                    count(AppText.laneCountSmall),
                    Expanded(child: fit(Text(word, style: _sized(AppText.smallStrong, 16, 18)))),
                  ],
                ),
              )
            // while the lane changes size its head can be a little shorter
            // than what is in it
            : OverflowBox(
                alignment: box.tall ? Alignment.topCenter : Alignment.center,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, box.tall ? tallHeadTop : 0, 12, 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: fit(count(box.step.smallHead ? AppText.laneCountSmall : AppText.laneCount))),
                          shape,
                        ],
                      ),
                      fit(Text(word, style: _sized(AppText.smallStrong, 14, 18))),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

/// Under the devices of a lane, as long as they are.
class LaneBody extends StatelessWidget {
  const LaneBody({super.key, required this.phone});
  final bool phone;

  static const _corners = BorderRadius.horizontal(left: Radius.circular(Corners.inner), right: Radius.circular(Corners.block));
  static const _cornersPhone = BorderRadius.vertical(top: Radius.circular(Corners.inner), bottom: Radius.circular(Corners.chosen));

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: context.colors.surfaceContainer, borderRadius: phone ? _cornersPhone : _corners),
  );
}

/// The ball at the centre of the network. Its name is under it in a wide
/// window, beside it in a narrow one.
class HubMark extends StatelessWidget {
  const HubMark({super.key, required this.wide});
  final bool wide;

  static final TextStyle nameStyle = AppText.label;
  static const int maxLines = 3;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: context.colors.inverseSurface, shape: BoxShape.circle),
    child: Icon(Symbols.dns_rounded, size: wide ? 44 : 24, fill: 1, color: context.colors.onInverseSurface, applyTextScaling: false),
  );
}
