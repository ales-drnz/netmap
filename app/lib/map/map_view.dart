// The map: the hub and a lane for each state. Beside the pane of a wide
// window it can be moved and zoomed; in a narrow one it is a part of the page
// that scrolls.
//
// Keyboard, wide: the map is one stop for Tab; the arrows move between
// devices, Enter opens one, Escape closes it, + and - zoom, 0 shows all.
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/theme.dart';
import '../widgets/pressable.dart';
import 'connectors.dart';
import 'lanes.dart';
import 'map_parts.dart';
import 'map_state.dart';
import 'viewport.dart';

/// Lays the map out only when something it depends on has changed.
class _LayoutMemo {
  Object? _of;
  MapLayout? _layout;
  NameRoom? _names;

  NameRoom names(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return _names?.scaler == scaler ? _names! : _names = NameRoom(scaler);
  }

  MapLayout call(Object of, MapLayout Function() make) {
    if (_layout == null || _of != of) {
      _of = of;
      _layout = make();
    }
    return _layout!;
  }
}

/// the hub's name; with no device at all, that too
String _hubText(L l, MapContent content) => [content.hub ?? l.hub, if (content.lanes.isEmpty) l.netDevicesCount(0)].join('\n');

class MapView extends ConsumerStatefulWidget {
  const MapView({super.key, required this.viewport});
  final MapViewport viewport;

  @override
  ConsumerState<MapView> createState() => MapViewState();
}

class MapViewState extends ConsumerState<MapView> {
  final _focus = FocusNode(debugLabel: 'map');
  final _nodes = <String, FocusNode>{};
  final _memo = _LayoutMemo();
  MapLayout? _layout;
  double _lastScale = 1;

  /// the focus came with a press: no ring around the map until a key is used
  bool _pressed = false;

  MapViewport get _viewport => widget.viewport;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (!_focus.hasFocus) _pressed = false;
    setState(() {});
  }

  void _open(String id) {
    ref.read(selectedDeviceProvider.notifier).select(id);
    ref.read(openDeviceProvider.notifier).select(id);
    // after a press the arrows go on from here
    if (!(_nodes[id]?.hasPrimaryFocus ?? false)) _focusByPress();
  }

  void _focusByPress() {
    _pressed = true;
    _focus.requestFocus();
  }

  /// Closes the open device. [refocus]: the focus was on something that goes
  /// away with it.
  void close({bool refocus = false}) {
    final id = ref.read(openDeviceProvider);
    ref.read(openDeviceProvider.notifier).select(null);
    if (refocus) (_nodes[id] ?? _focus).requestFocus();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    // the browser's own: the zoom of the page, back and forward
    final held = HardwareKeyboard.instance;
    if (held.isControlPressed || held.isAltPressed || held.isMetaPressed) return KeyEventResult.ignored;
    if (_pressed) setState(() => _pressed = false);
    switch (e.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
        _go(const Offset(1, 0));
      case LogicalKeyboardKey.arrowLeft:
        _go(const Offset(-1, 0));
      case LogicalKeyboardKey.arrowDown:
        _go(const Offset(0, 1));
      case LogicalKeyboardKey.arrowUp:
        _go(const Offset(0, -1));
      case LogicalKeyboardKey.equal || LogicalKeyboardKey.add || LogicalKeyboardKey.numpadAdd:
        _viewport.zoomBy(1.25);
      case LogicalKeyboardKey.minus || LogicalKeyboardKey.numpadSubtract:
        _viewport.zoomBy(.8);
      case LogicalKeyboardKey.digit0 || LogicalKeyboardKey.numpad0:
        _viewport.showAll();
      // (with a device open, Escape closes it: see MapPage)
      case LogicalKeyboardKey.escape when ref.read(openDeviceProvider) == null && ref.read(selectedDeviceProvider) != null:
        ref.read(selectedDeviceProvider.notifier).select(null);
        _focus.requestFocus();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _go(Offset direction) {
    final next = _layout?.next(ref.read(selectedDeviceProvider), direction) ?? _layout?.cell(ref.read(selectedDeviceProvider));
    if (next == null) return;
    ref.read(selectedDeviceProvider.notifier).select(next.device.id);
    _viewport.reveal(next.rect);
    _nodes[next.device.id]?.requestFocus();
  }

  void _onSignal(PointerSignalEvent e) => GestureBinding.instance.pointerSignalResolver.register(e, (e) {
    switch (e) {
      case PointerScrollEvent():
        _viewport.zoomBy(math.exp(-e.scrollDelta.dy / 500), focus: e.localPosition);
      case PointerScaleEvent():
        _viewport.zoomBy(e.scale, focus: e.localPosition);
    }
  });

  void _onScale(ScaleUpdateDetails d) {
    _viewport.panBy(d.focalPointDelta);
    _viewport.zoomBy(d.scale / _lastScale, focus: d.localFocalPoint);
    _lastScale = d.scale;
  }

  MapLayout _place(BuildContext context, MapContent content, Size window) {
    final g = PageGeometry.of(context);
    final hub = _hubText(L.of(context), content);
    final names = _memo.names(context);
    final top = g.top + MediaQuery.paddingOf(context).top;
    final area = Rect.fromLTRB(g.contentStart, top, window.width - Gaps.pane, math.max(top + 1, window.height - Gaps.pane));
    final layout = _memo((
      content,
      area,
      names,
      hub,
    ), () => layoutWide(content.lanes, area.size, names.room, hubName: names.hubName(hub, 104)));
    final scale = homeScale(layout, area.size);
    _viewport.settle(area, (at: area.topLeft + Offset(0, (area.height - layout.size.height * scale) / 2), scale: scale));
    return _layout = layout;
  }

  @override
  Widget build(BuildContext context) {
    final content = ref.watch(mapContentProvider);
    final l = L.of(context);
    final ring = _focus.hasPrimaryFocus && !_pressed && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: l.mapLabel,
        hint: l.mapHint,
        child: Listener(
          onPointerSignal: _onSignal,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: () {
              close();
              _focusByPress();
            },
            onScaleStart: (_) => _lastScale = 1,
            onScaleUpdate: _onScale,
            child: LayoutBuilder(
              builder: (context, box) {
                final layout = _place(context, content, box.biggest);
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      left: 0,
                      top: 0,
                      width: layout.size.width,
                      height: layout.size.height,
                      child: ListenableBuilder(
                        listenable: _viewport,
                        builder: (context, world) => Transform(
                          transform: Matrix4.identity()
                            ..translateByDouble(_viewport.place.at.dx, _viewport.place.at.dy, 0, 1)
                            ..scaleByDouble(_viewport.place.scale, _viewport.place.scale, 1, 1),
                          child: world,
                        ),
                        child: RepaintBoundary(
                          child: MapWorld(content: content, layout: layout, hubText: _hubText(l, content), onOpen: _open, nodes: _nodes),
                        ),
                      ),
                    ),
                    if (ring)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border.all(color: context.colors.primary, width: Pressable.ringWidth),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The map in a page that scrolls. A device opens on its own page.
class NarrowMap extends ConsumerStatefulWidget {
  const NarrowMap({super.key});

  @override
  ConsumerState<NarrowMap> createState() => _NarrowMapState();
}

class _NarrowMapState extends ConsumerState<NarrowMap> {
  final _memo = _LayoutMemo();

  @override
  Widget build(BuildContext context) {
    final content = ref.watch(mapContentProvider);
    final dots = ref.watch(showDotsProvider);
    final l = L.of(context);
    final phone = WindowSize.of(context) == WindowSize.compact;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l.mapLabel,
      child: LayoutBuilder(
        builder: (context, box) {
          final names = _memo.names(context);
          final layout = _memo((
            content,
            box.maxWidth,
            names,
            phone,
            dots,
          ), () => layoutNarrow(content.lanes, box.maxWidth, names.room, phone: phone, dots: dots));
          return SizedBox(
            height: layout.size.height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: MapWorld(
                    content: content,
                    dots: dots,
                    layout: layout,
                    phone: phone,
                    hubText: _hubText(l, content),
                    onOpen: (id) => context.go('/devices/$id'),
                  ),
                ),
                if (content.lanes.isNotEmpty)
                  Positioned(
                    right: 0,
                    top: (hubSizeNarrow - minTarget) / 2,
                    child: Pressable(
                      onPressed: ref.read(showDotsProvider.notifier).toggle,
                      color: context.colors.surfaceContainer,
                      pressedCorners: Corners.all(Corners.pressed),
                      selected: dots,
                      tooltip: l.zoomFit,
                      label: l.zoomFit,
                      child: Icon(dots ? Symbols.add_rounded : Symbols.fit_screen_rounded),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Everything in its place. When a device changes lane, or names go, each part
/// travels from where it was; when only the window changes it is there at once.
class MapWorld extends ConsumerStatefulWidget {
  const MapWorld({
    super.key,
    required this.content,
    required this.layout,
    required this.hubText,
    required this.onOpen,
    this.nodes,
    this.dots = false,
    this.phone = false,
  });
  final MapContent content;
  final MapLayout layout;
  final String hubText;
  final void Function(String id) onOpen;

  /// see [MapCell.nodes]
  final Map<String, FocusNode>? nodes;
  final bool dots;
  final bool phone;

  @override
  ConsumerState<MapWorld> createState() => _MapWorldState();
}

class _MapWorldState extends ConsumerState<MapWorld> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController.unbounded(vsync: this, value: 1);
  late MapLayout _from = widget.layout;

  /// the devices that change lane: they pass over the others
  Set<String> _travelling = const {};

  @override
  void didUpdateWidget(MapWorld old) {
    super.didUpdateWidget(old);
    if (identical(old.layout, widget.layout)) return;
    final moves = (old.content != widget.content || old.dots != widget.dots) && old.layout.wide == widget.layout.wide;
    if (!moves || Motion.reduced(context)) {
      _t.value = 1;
      return;
    }
    _from = old.layout.lerpFrom(_from, _t.value);
    final lanes = {for (final c in old.layout.cells) c.device.id: c.device.status};
    _travelling = {
      for (final c in widget.layout.cells)
        if (lanes[c.device.id] case final before? when before != c.device.status) c.device.id,
    };
    runSpring(_t, Motion.defaultSpatial);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context) && _t.isAnimating) _t.value = 1;
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final wide = layout.wide;
    final dashed = ref.watch(staleProvider);
    final colors = context.links;

    // made once, not at every frame of a motion: only their places change then
    Widget ordered(int at, Widget child) => MergeSemantics(
      child: Semantics(sortKey: OrdinalSortKey(at.toDouble()), child: child),
    );
    var order = 0;
    final hub = ordered(order++, _HubName(text: widget.hubText, wide: wide));
    final bodies = [for (final _ in layout.lanes) LaneBody(phone: widget.phone)];
    final heads = <Widget>[];
    final cells = <Widget>[];
    var next = 0;
    for (final lane in layout.lanes) {
      heads.add(ordered(order++, LaneHead(box: lane, phone: widget.phone)));
      for (final _ in lane.lane.devices) {
        cells.add(ordered(order++, MapCell(box: layout.cells[next++], onOpen: widget.onOpen, nodes: widget.nodes)));
      }
    }
    final bands = [for (final b in layout.bands) PersonBand(box: b)];
    final ball = HubMark(wide: wide);

    return FocusRingLayer(
      child: AnimatedBuilder(
        animation: _t,
        builder: (context, _) {
          final now = layout.lerpFrom(_from, _t.value);
          Widget cell(int i) => Positioned.fromRect(key: ValueKey(now.cells[i].device.id), rect: now.cells[i].rect, child: cells[i]);
          bool travels(int i) => _t.value != 1 && _travelling.contains(now.cells[i].device.id);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                key: const ValueKey('connectors'),
                child: CustomPaint(
                  painter: Connectors(layout: now, colors: colors, dashed: dashed),
                ),
              ),
              Positioned.fromRect(key: const ValueKey('hub'), rect: now.hub, child: ball),
              Positioned(
                key: const ValueKey('hub name'),
                left: wide ? 0 : now.hub.right + Gaps.row,
                top: wide ? now.hub.bottom + 8 : 0,
                width: wide ? 104 : math.max(0, layout.size.width - hubSizeNarrow - minTarget - 2 * Gaps.row),
                height: wide ? null : hubSizeNarrow,
                child: hub,
              ),
              for (final (i, l) in now.lanes.indexed) ...[
                Positioned.fromRect(key: ValueKey((l.lane.status, 'body')), rect: l.body, child: bodies[i]),
                Positioned.fromRect(key: ValueKey((l.lane.status, 'head')), rect: l.head, child: heads[i]),
              ],
              for (final (i, b) in now.bands.indexed)
                Positioned.fromRect(key: ValueKey((b.status, b.group.owner)), rect: b.rect, child: bands[i]),
              for (var i = 0; i < cells.length; i++)
                if (!travels(i)) cell(i),
              for (var i = 0; i < cells.length; i++)
                if (travels(i)) cell(i),
            ],
          );
        },
      ),
    );
  }
}

class _HubName extends StatelessWidget {
  const _HubName({required this.text, required this.wide});
  final String text;
  final bool wide;

  @override
  Widget build(BuildContext context) => Align(
    alignment: wide ? Alignment.topCenter : AlignmentDirectional.centerStart,
    heightFactor: wide ? 1 : null,
    child: Text(
      text,
      textAlign: wide ? TextAlign.center : null,
      maxLines: wide ? HubMark.maxLines : 2,
      overflow: TextOverflow.ellipsis,
      style: wide ? HubMark.nameStyle : AppText.title,
    ),
  );
}
