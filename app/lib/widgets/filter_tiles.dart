// Filters that are also the counts: a tile for each, with how many there are.
import 'package:material_ui/material_ui.dart';

import '../data/model.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart';
import 'link_shape.dart';
import 'pressable.dart';

/// One filter. `status` adds the shape of a link before the count.
typedef FilterTile<T> = ({T value, String word, int count, DeviceStatus? status});

class FilterTiles<T> extends StatelessWidget {
  const FilterTiles({super.key, required this.items, required this.value, required this.onChanged});
  final List<FilterTile<T>> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: L.of(context).filter,
    child: FocusRingLayer(
      child: LayoutBuilder(
        builder: (context, box) {
          final row = WindowSize.of(context) == WindowSize.medium;
          // with large text fewer stand side by side, so that no word is cut
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final least = scale * (row && scale <= 1.3 ? 78 : 92);
          final room = (box.maxWidth / least).floor().clamp(1, items.length);
          // four stand two by two: three and one would leave a hole
          final columns = row ? room : room.clamp(1, items.length == 4 ? 2 : 3);
          final rows = (items.length / columns).ceil();
          return Column(
            mainAxisSize: MainAxisSize.min,
            spacing: Gaps.segment,
            children: [
              for (var r = 0; r < rows; r++)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Gaps.segment,
                    children: [
                      // a last row with fewer of them is as wide as the others
                      for (var i = r * columns; i < (r + 1) * columns && i < items.length; i++)
                        Expanded(child: _tile(context, i, columns, row ? 12 : 16)),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );

  /// large corners at the four corners of the whole
  BorderRadius _corners(int i, int columns) {
    final last = items.length - 1;
    Radius r(bool outer) => Radius.circular(outer ? Corners.list : Corners.inner);
    return BorderRadius.only(
      topLeft: r(i == 0),
      topRight: r(i == columns - 1),
      bottomLeft: r(i == last - last % columns),
      bottomRight: r(i == last),
    );
  }

  Widget _tile(BuildContext context, int i, int columns, double start) {
    final item = items[i];
    final on = item.value == value;
    final c = context.colors;
    return Pressable(
      onPressed: item.count == 0 && !on ? null : () => onChanged(item.value),
      selected: on,
      label: '${item.word}, ${item.count}',
      color: on ? c.primary : c.surfaceContainer,
      foreground: on ? c.onPrimary : null,
      corners: on ? Corners.all(Corners.chosen) : _corners(i, columns),
      pressedCorners: Corners.all(on ? Corners.chosen : Corners.pressed),
      minSize: const Size(0, 64),
      padding: EdgeInsets.fromLTRB(start, 8, 8, 8),
      align: AlignmentDirectional.centerStart,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              if (item.status != null && !on) LinkShape(status: item.status!, size: 14),
              Flexible(child: Text('${item.count}', style: AppText.tileCount)),
            ],
          ),
          Text(item.word, style: AppText.small.weight(560)),
        ],
      ),
    );
  }
}
