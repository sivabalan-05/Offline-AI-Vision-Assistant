import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/buttons.dart';
import '../design/glass.dart';
import '../design/palette.dart';
import '../design/sea.dart';
import '../design/signs.dart';
import '../read/bus/bus_reader.dart';
import '../speech.dart';
import '../words.dart';
import 'message_screen.dart';
import 'page_frame.dart';

/// The number and the places on the board of a bus. The glass is bright only when the number is sure.
/// It always advises to ask someone, because a wrong bus is worse than a question.
class BusScreen extends StatefulWidget {
  const BusScreen({super.key, required this.answer, this.photo, required this.again});

  final BusAnswer answer;

  /// The photo of the bus. It is only in memory and gone when this screen closes.
  final Uint8List? photo;
  final void Function(BuildContext context) again;

  List<Line> get lines => [
        answer.number == null ? const Line(Words.noNumber) : Line(Words.busNumber, answer.number),
        if (answer.places.isNotEmpty)
          Line(Words.onTheBoard, answer.places.map((p) => p.english).join(', '),
              answer.places.map((p) => p.tamil).join(', ')),
        const Line(Words.askToBeSure),
      ];

  @override
  State<BusScreen> createState() => _BusScreenState();
}

class _BusScreenState extends State<BusScreen> {
  @override
  void initState() {
    super.initState();
    _tell();
  }

  void _tell() {
    final app = App.read(context);
    widget.answer.number == null ? app.pulse.care() : app.pulse.go();
    app.voice.say(widget.lines);
  }

  @override
  Widget build(BuildContext context) {
    final BusAnswer(:number, :places) = widget.answer;
    final photo = widget.photo;
    Text words(String text, double size, [FontWeight weight = FontWeight.w500]) =>
        Text(text, textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: letters(size, weight: weight, height: 1.2));
    final answer = TwoParts(
      first: const SizedBox.expand(), // here the bus itself can be seen
      second: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 400),
        child: GlassButton(
          kind: number == null ? GlassKind.dim : GlassKind.lit,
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
                  if (number == null)
                    words(Words.noNumber, 38, FontWeight.w700)
                  else
                    FittedBox(fit: BoxFit.scaleDown, child: words(number, 130, FontWeight.w700)),
                  if (places.isNotEmpty) words(places.map((p) => p.english).join(', '), 34),
                  const SizedBox(height: 14),
                  words(Words.askToBeSure, 24),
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
