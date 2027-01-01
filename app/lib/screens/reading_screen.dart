import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/buttons.dart';
import '../design/glass.dart';
import '../design/palette.dart';
import '../design/sea.dart';
import '../design/signs.dart';
import '../speech.dart';
import '../words.dart';
import 'message_screen.dart';
import 'page_frame.dart';

/// The answer for a bus, a medicine or a sign: a large glass card above the photo. The glass is bright only when the answer is sure.
/// Touching the card says the answer again.
class ReadingScreen extends StatefulWidget {
  const ReadingScreen({super.key, required this.lines, required this.sure, required this.words, this.photo, required this.again});

  /// What the voice says.
  final List<Line> lines;
  final bool sure;

  /// What stands on the card: each text with its size. A short one, such as a bus number, can be very large.
  final List<(String, double)> words;

  /// The photo is only in memory and gone when this screen closes.
  final Uint8List? photo;
  final void Function(BuildContext context) again;

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  @override
  void initState() {
    super.initState();
    _tell();
  }

  void _tell() {
    final app = App.read(context);
    widget.sure ? app.pulse.go() : app.pulse.care();
    app.voice.say(widget.lines);
  }

  Widget _text(String text, double size, {required bool first}) {
    final words = Text(text,
        textAlign: TextAlign.center,
        textScaler: TextScaler.noScaling,
        style: letters(size, weight: first ? FontWeight.w700 : FontWeight.w500, height: 1.2));
    return size > 100 ? FittedBox(fit: BoxFit.scaleDown, child: words) : words;
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    final answer = TwoParts(
      first: const SizedBox.expand(), // here the photo itself can be seen
      second: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 400),
        child: GlassButton(
          kind: widget.sure ? GlassKind.lit : GlassKind.dim,
          radius: 52,
          lines: widget.lines,
          onTap: _tell, // hear it again
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            // The words already fill the card, so the phone's text size must not grow them again.
            child: Shrink(
              alignment: Alignment.center,
              child: SizedBox(
                width: 320,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final (i, (text, size)) in widget.words.indexed) ...[
                    if (i > 0 && i == widget.words.length - 1) const SizedBox(height: 14),
                    _text(text, size, first: i == 0),
                  ],
                ]),
              ),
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
