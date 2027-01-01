import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../read/text/arrange.dart';
import '../speech.dart';
import '../words.dart';
import 'reading_screen.dart';

/// The text of a sign or a paper. The voice says all of it, each row in its own language. The card shows the first rows, with
/// Tamil in English letters. The glass is bright only when nothing large was left out.
class TextScreen extends StatelessWidget {
  const TextScreen({super.key, required this.answer, this.photo, required this.again});

  final SignText answer;
  final Uint8List? photo;
  final void Function(BuildContext context) again;

  static const _shown = 5; // rows; more would be too small to see

  @override
  Widget build(BuildContext context) {
    final lines = [
      for (final row in answer.rows) Line.written(row),
      if (answer.missing) const Line(Words.someNotClear),
    ];
    return ReadingScreen(
      lines: lines,
      sure: !answer.missing,
      words: [
        for (final (i, line) in lines.where((line) => line.written).take(_shown).indexed) (line.text, i == 0 ? 42 : 30),
        if (answer.missing) (Words.someNotClear, 24),
      ],
      photo: photo,
      again: again,
    );
  }
}
