import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/buttons.dart';
import '../design/glass.dart';
import '../design/palette.dart';
import '../design/sea.dart';
import '../design/signs.dart';
import '../read/note_edge.dart';
import '../speech.dart';
import '../words.dart';
import 'message_screen.dart';
import 'page_frame.dart';

/// The value of a note on bright glass, because the app is sure. One dot appears for each raised line
/// on the edge of the note, together with one push in the hand.
class AnswerScreen extends StatefulWidget {
  const AnswerScreen({super.key, required this.value, this.photo, required this.again});

  final int value;

  /// The photo of the note. It is only in memory and gone when this screen closes.
  final Uint8List? photo;
  final void Function(BuildContext context) again;

  @override
  State<AnswerScreen> createState() => _AnswerScreenState();
}

class _AnswerScreenState extends State<AnswerScreen> with SingleTickerProviderStateMixin {
  late final int _lines = raisedLines(widget.value);
  late final _dots = AnimationController(vsync: this, duration: Duration(milliseconds: 220 * _lines + 1));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tell());
  }

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  void _tell() {
    if (!mounted) return;
    final app = App.read(context);
    app.say(Words.rupees(widget.value));
    _lines == 0 ? app.pulse.go() : app.pulse.count(_lines);
    MediaQuery.disableAnimationsOf(context) ? _dots.value = 1 : _dots.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    final answer = TwoParts(
      first: const SizedBox.expand(), // here the note itself can be seen
      second: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 380),
        child: GlassButton(
          kind: GlassKind.lit,
          radius: 52,
          lines: [Line(Words.rupees(widget.value))],
          onTap: _tell, // hear it again
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            // The words already fill the card, so the phone's text size must not grow them again.
            child: Shrink(
              alignment: Alignment.center,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CustomPaint(size: const Size(200, 14), painter: EdgeDots(_lines, _dots)),
                const SizedBox(height: 14),
                Text('${widget.value}',
                    textScaler: TextScaler.noScaling, style: letters(168, weight: FontWeight.w700, height: 1)),
                Text('rupees', textScaler: TextScaler.noScaling, style: letters(44)),
              ]),
            ),
          ),
        ),
      ),
      foot: Foot(
        left: LongButton(Words.home, sign: Sign.home, onTap: () => Navigator.of(context).pop()),
        right: LongButton(Words.again, sign: Sign.again, onTap: () => widget.again(context)),
      ),
    );
    return photo == null ? SeaScreen(child: answer) : Scaffold(body: PhotoScreen(photo: TakenPhoto(photo), child: answer));
  }
}

class EdgeDots extends CustomPainter {
  EdgeDots(this.lines, this.progress) : super(repaint: progress);

  final int lines;
  final Animation<double> progress;

  static const _gap = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    final shown = (progress.value * lines).ceil();
    for (var i = 0; i < shown; i++) {
      canvas.drawCircle(Offset(size.width / 2 + (i - (lines - 1) / 2) * _gap, size.height / 2), 7, Paint()..color = deep);
    }
  }

  @override
  bool shouldRepaint(EdgeDots old) => old.lines != lines;
}
