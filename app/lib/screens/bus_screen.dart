import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../read/bus/bus_reader.dart';
import '../speech.dart';
import '../words.dart';
import 'reading_screen.dart';

/// The number and the places on the board of a bus.
/// It always advises to ask someone, because a wrong bus is worse than a question.
class BusScreen extends StatelessWidget {
  const BusScreen({super.key, required this.answer, this.photo, required this.again});

  final BusAnswer answer;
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
  Widget build(BuildContext context) => ReadingScreen(
        lines: lines,
        sure: answer.number != null,
        words: [
          answer.number == null ? (Words.noNumber, 38) : (answer.number!, 130),
          if (answer.places.isNotEmpty) (answer.places.map((p) => p.english).join(', '), 34),
          (Words.askToBeSure, 24),
        ],
        photo: photo,
        again: again,
      );
}
