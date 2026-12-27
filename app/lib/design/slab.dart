import 'package:material_ui/material_ui.dart';

import '../speech.dart';
import 'palette.dart';
import 'pressable.dart';
import 'type.dart';

/// A large area to press. It swaps its two colours while a finger is on it.
class Slab extends StatelessWidget {
  const Slab({
    super.key,
    required this.ground,
    required this.lines,
    required this.onTap,
    required this.builder,
    this.hint,
    this.selected,
  });

  final Ground ground;
  final List<Line> lines;
  final Line? hint;
  final bool? selected;
  final VoidCallback onTap;
  final Widget Function(BuildContext context, Ground ground) builder;

  @override
  Widget build(BuildContext context) => Pressable(
        lines: lines,
        hint: hint,
        selected: selected,
        onTap: onTap,
        builder: (context, {required down, required focused}) {
          final shown = down ? Ground(ground.ink, ground.floor, ground.raised, ground.groove) : ground;
          return Container(
            color: shown.floor,
            foregroundDecoration: focused ? BoxDecoration(border: Border.all(color: ground.ink, width: 6)) : null,
            child: builder(context, shown),
          );
        },
      );
}

/// A slab with one line of text, for actions such as "Again" and "Home".
class TextSlab extends StatelessWidget {
  const TextSlab(this.text, {super.key, required this.ground, required this.onTap, this.size = 30, this.selected});

  final String text;
  final Ground ground;
  final VoidCallback onTap;
  final double size;
  final bool? selected;

  @override
  Widget build(BuildContext context) => Slab(
        ground: ground,
        lines: [Line(text)],
        selected: selected,
        onTap: onTap,
        builder: (context, g) => Container(
          constraints: const BoxConstraints(minHeight: 80),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Text(text, style: anek(size, weight: 650, color: g.ink, height: 1.15)),
        ),
      );
}
