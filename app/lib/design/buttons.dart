import 'package:material_ui/material_ui.dart';

import '../speech.dart';
import 'glass.dart';
import 'palette.dart';
import 'pressable.dart';
import 'signs.dart';

/// Draws a sign in the colour of the letters around it.
class SignIcon extends StatelessWidget {
  const SignIcon(this.sign, {super.key, this.size = 28, this.color});

  final Sign sign;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size), painter: _SignPainter(sign, color ?? DefaultTextStyle.of(context).style.color ?? white));
}

class _SignPainter extends CustomPainter {
  const _SignPainter(this.sign, this.color);

  final Sign sign;
  final Color color;

  /// Thin signs get an extra line around them, so that they are as strong as the filled ones.
  static const _thin = {Sign.stop, Sign.add, Sign.left, Sign.right, Sign.up, Sign.down, Sign.again};

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 56);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    if (sign == Sign.check || sign == Sign.walk) {
      canvas.drawPath(sign.path, pen..strokeWidth = 6.5);
      return;
    }
    canvas.drawPath(sign.path, Paint()..color = color);
    if (_thin.contains(sign)) canvas.drawPath(sign.path, pen..strokeWidth = 3.4);
  }

  @override
  bool shouldRepaint(_SignPainter old) => old.sign != sign || old.color != color;
}

/// A piece of glass that can be pressed.
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    this.kind = GlassKind.dim,
    required this.radius,
    required this.lines,
    required this.onTap,
    required this.child,
    this.hint,
    this.selected,
  });

  final GlassKind kind;
  final double radius;
  final List<Line> lines;
  final Line? hint;
  final bool? selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Pressable(
        lines: lines,
        hint: hint,
        selected: selected,
        onTap: onTap,
        builder: (context, {required down, required focused}) =>
            Glass(kind: kind, radius: radius, down: down, focused: focused, child: child),
      );
}

/// A long button with a sign and one line of text.
class LongButton extends StatelessWidget {
  const LongButton(this.text, {super.key, this.sign, this.kind = GlassKind.dim, this.selected, this.height = 76, required this.onTap});

  final String text;
  final Sign? sign;
  final GlassKind kind;
  final bool? selected;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GlassButton(
        kind: kind,
        radius: height / 2,
        lines: [Line(text)],
        selected: selected,
        onTap: onTap,
        child: Container(
          height: height,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Shrink(
            alignment: Alignment.center,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (sign != null) ...[SignIcon(sign!), const SizedBox(width: 10)],
              Text(text, style: letters(23, weight: FontWeight.w700)),
            ]),
          ),
        ),
      );
}

/// The buttons at the bottom of every screen. Left always goes back, right goes on.
class Foot extends StatelessWidget {
  const Foot({super.key, required this.left, this.right});

  final Widget left;
  final Widget? right;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 16),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 712),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
              child: Row(children: [
                Expanded(child: left),
                if (right != null) ...[const SizedBox(width: 12), Expanded(child: right!)],
              ]),
            ),
          ),
        ),
      );
}

/// With very large letters a word gets smaller instead of breaking in the middle.
class Shrink extends StatelessWidget {
  const Shrink({super.key, this.alignment = Alignment.centerLeft, required this.child});

  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child);
}
