import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/palette.dart';
import '../design/pressable.dart';
import '../design/slab.dart';
import '../design/type.dart';
import '../read/note_look.dart';
import '../speech.dart';
import '../words.dart';

/// The value of a note. The screen takes the colour of the note itself, and the raised lines
/// on its edge appear one by one, with one push in the hand for each.
class AnswerScreen extends StatefulWidget {
  const AnswerScreen({super.key, required this.value, required this.again});

  final int value;
  final void Function(BuildContext context) again;

  @override
  State<AnswerScreen> createState() => _AnswerScreenState();
}

class _AnswerScreenState extends State<AnswerScreen> with SingleTickerProviderStateMixin {
  late final NoteLook _note = NoteLook.of(widget.value);
  late final _lines = AnimationController(vsync: this, duration: Duration(milliseconds: 220 * _note.lines + 1));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tell());
  }

  @override
  void dispose() {
    _lines.dispose();
    super.dispose();
  }

  void _tell() {
    if (!mounted) return;
    final app = App.read(context);
    app.say(Words.rupees(widget.value));
    _note.lines == 0 ? app.pulse.go() : app.pulse.count(_note.lines);
    MediaQuery.disableAnimationsOf(context) ? _lines.value = 1 : _lines.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final other = Ground(_note.ink, _note.colour, _note.ink, _note.ink);
    return Scaffold(
      backgroundColor: _note.colour,
      body: Column(children: [
        Expanded(
          child: Pressable(
            lines: [Line(Words.rupees(widget.value))],
            onTap: _tell, // hear it again
            builder: (context, {required down, required focused}) => Container(
              foregroundDecoration: focused ? BoxDecoration(border: Border.all(color: _note.ink, width: 6)) : null,
              child: CustomPaint(
                painter: _EdgeLines(_note, _lines),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: _note.lines == 0 ? 24 : _EdgeLines.width + 20),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 260),
                            child: FillWord('${widget.value}', color: _note.ink, weight: 800),
                          ),
                        ),
                        SizedBox(height: 64, child: FillWord('rupees', color: _note.ink, maxSize: 52, weight: 600)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: TextSlab(Words.again, size: 44, ground: other, onTap: () => widget.again(context)),
        ),
        Container(height: 3, color: _note.colour),
        ColoredBox(
          color: other.floor,
          child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              child: TextSlab(Words.home, ground: other, onTap: () => Navigator.of(context).pop()),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The slanted raised lines on both edges of the note.
class _EdgeLines extends CustomPainter {
  _EdgeLines(this.note, this.progress) : super(repaint: progress);

  final NoteLook note;
  final Animation<double> progress;

  static const width = 44.0;
  static const _gap = 38.0;
  static const _slant = 26.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (note.lines == 0) return;
    final pen = Paint()
      ..color = note.ink
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.butt;
    final shown = (progress.value * note.lines).ceil();
    // The 200 rupee note leaves room in the middle for its two circles.
    final slots = note.lines + (note.circles ? 2 : 0);
    final top = (size.height - (slots - 1) * _gap) / 2;
    for (var i = 0; i < shown; i++) {
      final slot = note.circles && i >= note.lines / 2 ? i + 2 : i;
      final y = top + slot * _gap;
      canvas.drawLine(Offset(-4, y + _slant / 2), Offset(width, y - _slant / 2), pen);
      canvas.drawLine(Offset(size.width + 4, y - _slant / 2), Offset(size.width - width, y + _slant / 2), pen);
    }
    if (note.circles && shown > note.lines / 2) {
      for (final slot in [note.lines / 2, note.lines / 2 + 1]) {
        final y = top + slot * _gap;
        canvas.drawCircle(Offset(width / 2, y), 9, pen);
        canvas.drawCircle(Offset(size.width - width / 2, y), 9, pen);
      }
    }
  }

  @override
  bool shouldRepaint(_EdgeLines old) => old.note != note;
}
