// A word in a pill: "You".
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, required this.color, required this.foreground, this.small = false});
  final String text;
  final Color color;
  final Color foreground;

  /// 20 high, in a row; 24 otherwise
  final bool small;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
    child: Padding(
      padding: small ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2) : const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: Text(text, style: (small ? AppText.tinyStrong : AppText.smallStrong).weight(700).copyWith(color: foreground)),
    ),
  );
}
