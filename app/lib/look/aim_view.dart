import 'package:material_ui/material_ui.dart';

import '../design/palette.dart';
import '../design/paving.dart';
import '../design/pressable.dart';
import '../design/slab.dart';
import '../design/type.dart';
import '../speech.dart';
import '../words.dart';
import 'aimer.dart';

/// The camera picture with a frame of paving around it. The side to move towards grows wide;
/// when the aim is right, all four sides close into one frame. In the dark they turn to domes.
class AimView extends StatelessWidget {
  const AimView({
    super.key,
    required this.aim,
    required this.preview,
    required this.lightOn,
    required this.onTakeNow,
    required this.onStop,
    required this.onLight,
  });

  final Aim aim;
  final Widget preview;
  final bool lightOn;
  final VoidCallback onTakeNow;
  final VoidCallback onStop;

  /// null on a computer, which has no light. There the button takes the photo instead.
  final VoidCallback? onLight;

  static String textFor(Aim aim) => switch (aim) {
        Aim.searching => Words.findNote,
        Aim.tooDark => Words.tooDark,
        Aim.left => Words.left,
        Aim.right => Words.right,
        Aim.up => Words.up,
        Aim.down => Words.down,
        Aim.holdStill => Words.holdStill,
        Aim.ready => Words.reading,
      };

  double _side(Aim side) {
    if (aim == side) return 112;
    return switch (aim) { Aim.tooDark || Aim.holdStill || Aim.ready => 32, _ => 0 };
  }

  @override
  Widget build(BuildContext context) {
    final grounds = Grounds.of(context);
    final g = grounds.main;
    final tread = aim == Aim.tooDark ? Tread.domes : Tread.bars;
    final still = MediaQuery.disableAnimationsOf(context);

    Widget strip(Aim side) {
      final sideways = side == Aim.left || side == Aim.right;
      final wide = aim == side;
      return AnimatedContainer(
        duration: still ? Duration.zero : const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        width: sideways ? _side(side) : null,
        height: sideways ? null : _side(side),
        // A wide strip has bars that point where to go; a closed frame has bars that run around it.
        child: Paving(tread: tread, ground: g, along: sideways == wide ? Axis.horizontal : Axis.vertical),
      );
    }

    final picture = Stack(fit: StackFit.expand, children: [
      preview,
      Align(alignment: Alignment.centerLeft, child: strip(Aim.left)),
      Align(alignment: Alignment.centerRight, child: strip(Aim.right)),
      Align(alignment: Alignment.topCenter, child: strip(Aim.up)),
      Align(alignment: Alignment.bottomCenter, child: strip(Aim.down)),
    ]);
    final word = textFor(aim);
    final light = lightOn ? Words.lightOff : Words.lightOn;

    return ColoredBox(
      color: g.floor,
      child: Column(children: [
        Expanded(
          child: onLight == null
              ? ExcludeSemantics(child: picture)
              : Pressable(
                  lines: const [Line(Words.takeNow)],
                  onTap: onTakeNow,
                  builder: (context, {required down, required focused}) => picture,
                ),
        ),
        Container(
          height: 148,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Spoken([Line(word)], child: FillWord(word, color: g.ink, maxSize: 112)),
        ),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: TextSlab(Words.stop, ground: grounds.other, onTap: onStop)),
            Container(width: 3, color: g.floor),
            Expanded(
                child: onLight == null
                    ? TextSlab(Words.takeNow, ground: grounds.other, onTap: onTakeNow)
                    : TextSlab(light, ground: grounds.other, onTap: onLight!)),
          ]),
        ),
        ColoredBox(
            color: grounds.other.floor,
            child: SizedBox(height: MediaQuery.paddingOf(context).bottom, width: double.infinity)),
      ]),
    );
  }
}
