import 'package:material_ui/material_ui.dart';

import '../design/glass.dart';
import '../design/palette.dart';
import '../design/pressable.dart';
import '../speech.dart';

/// Rows on one shared piece of glass, with a thin line between them.
class GlassRows extends StatelessWidget {
  const GlassRows({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Glass(
        radius: 36,
        child: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Column(children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) Container(height: 1, color: Skin.of(context).ink.withValues(alpha: .26)),
              IntrinsicHeight(child: row),
            ],
          ]),
        ),
      );
}

/// One pressable part of such a row.
class RowPart extends StatelessWidget {
  const RowPart({super.key, required this.lines, this.selected, required this.onTap, required this.child});

  final List<Line> lines;
  final bool? selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Pressable(
        lines: lines,
        selected: selected,
        onTap: onTap,
        builder: (context, {required down, required focused}) => Container(
          constraints: const BoxConstraints(minHeight: 88),
          alignment: Alignment.centerLeft,
          foregroundDecoration: focused
              ? BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: Skin.of(context).ink, width: 5))
              : null,
          child: Opacity(opacity: down ? .6 : 1, child: child),
        ),
      );
}
