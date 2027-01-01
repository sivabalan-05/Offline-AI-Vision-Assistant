import 'package:material_ui/material_ui.dart';

import '../design/buttons.dart';
import '../design/glass.dart';
import '../design/palette.dart';
import '../design/pressable.dart';
import '../design/sea.dart';
import '../design/signs.dart';
import '../modes.dart';
import '../speech.dart';
import '../words.dart';
import 'aimer.dart';

/// The camera picture with one round lens in the middle: bring the note, the bus, the medicine or the sign into it. A dark drop on its edge points
/// where to go. When the aim is right, the lens fills with light.
class AimView extends StatelessWidget {
  const AimView({
    super.key,
    this.mode = Mode.currency,
    required this.aim,
    required this.preview,
    required this.lightOn,
    required this.onTakeNow,
    required this.onStop,
    required this.onLight,
  });

  final Mode mode;
  final Aim aim;
  final Widget preview;
  final bool lightOn;
  final VoidCallback onTakeNow;
  final VoidCallback onStop;

  /// null on a computer, which has no light. There the button takes the photo instead.
  final VoidCallback? onLight;

  static String textFor(Aim aim, Mode mode) => switch (aim) {
        Aim.searching => switch (mode) { Mode.bus => Words.findBus, Mode.medicine => Words.findStrip, Mode.text => Words.findText, Mode.scene => Words.pointAhead, _ => Words.findNote },
        Aim.tooDark => Words.tooDark,
        Aim.left => Words.left,
        Aim.right => Words.right,
        Aim.up => Words.up,
        Aim.down => Words.down,
        Aim.holdStill => Words.holdStill,
        Aim.ready => Words.reading,
      };

  @override
  Widget build(BuildContext context) {
    final word = textFor(aim, mode);
    final lens = LayoutBuilder(
      builder: (context, box) => Center(child: _Lens(aim: aim, size: (box.biggest.shortestSide * .82).clamp(0.0, 420.0))),
    );
    return PhotoScreen(
      photo: preview,
      child: Column(children: [
        Expanded(
          child: SafeArea(
            bottom: false,
            child: onLight == null
                ? ExcludeSemantics(child: lens)
                : Pressable(
                    lines: const [Line(Words.takeNow)],
                    onTap: onTakeNow,
                    builder: (context, {required down, required focused}) => lens,
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Glass(
            radius: 44,
            child: Container(
              height: 116,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Spoken([Line(word)],
                  child: Shrink(alignment: Alignment.center, child: Text(word, style: letters(56, weight: FontWeight.w700)))),
            ),
          ),
        ),
        Foot(
          left: LongButton(Words.stop, sign: Sign.stop, onTap: onStop),
          right: onLight == null
              ? LongButton(Words.takeNow, sign: Sign.camera, onTap: onTakeNow)
              : LongButton(lightOn ? Words.lightOff : Words.lightOn, sign: Sign.light, onTap: onLight!),
        ),
      ]),
    );
  }
}

class _Lens extends StatelessWidget {
  const _Lens({required this.aim, required this.size});

  final Aim aim;
  final double size;

  static const _drop = 84.0;

  @override
  Widget build(BuildContext context) {
    final time = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220);
    final light = switch (aim) { Aim.ready => .7, Aim.holdStill => .22, _ => .03 };
    final (sign, place) = switch (aim) {
      Aim.left => (Sign.left, Alignment.centerLeft),
      Aim.right => (Sign.right, Alignment.centerRight),
      Aim.up => (Sign.up, Alignment.topCenter),
      Aim.down => (Sign.down, Alignment.bottomCenter),
      _ => (null, Alignment.center),
    };
    return SizedBox.square(
      dimension: size + _drop / 2,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox.square(
          dimension: size,
          child: CustomPaint(
            foregroundPainter: const _Ring(),
            child: AnimatedContainer(
                duration: time, decoration: BoxDecoration(shape: BoxShape.circle, color: white.withValues(alpha: light))),
          ),
        ),
        if (sign != null)
          AnimatedAlign(
            duration: time,
            curve: Curves.easeOut,
            alignment: place,
            child: Glass(
                radius: _drop / 2, child: SizedBox.square(dimension: _drop, child: Center(child: SignIcon(sign, size: 46)))),
          ),
      ]),
    );
  }
}

/// The edge of the lens. The dark line around the bright one keeps it visible on a white table.
class _Ring extends CustomPainter {
  const _Ring();

  @override
  void paint(Canvas canvas, Size size) {
    Paint pen(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = width;
    final middle = size.center(Offset.zero), r = size.width / 2 - 4;
    if (r <= 0) return;
    canvas
      ..drawCircle(middle, r, pen(const Color(0x660A1B2A), 9))
      ..drawCircle(middle, r, pen(const Color(0xF2FFFFFF), 4));
  }

  @override
  bool shouldRepaint(_Ring old) => false;
}
