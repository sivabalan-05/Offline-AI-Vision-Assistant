import 'package:flutter/foundation.dart';

import '../picture.dart';
import 'ocr.dart';
import 'text_finder.dart';

/// One line of text in the photo.
class TextLine {
  const TextLine(this.text, this.score, this.turn, this.corners);

  final String text;
  final double score; // how sure the OCR is, from 0 to 1
  final int turn; // how the text lies: 0 upright, 1 reads downwards, 2 upside down, 3 reads upwards

  /// Top left, top right, bottom right and bottom left, in the direction of reading.
  final List<Dot> corners;

  double get down => corners[0].y;
  double get along => corners[0].x;
}

const _sureText = .7; // lines with a lower score are dropped
const _sureTurn = .95; // with this score the line is not read a second time

/// All lines of text, in the order in which a person reads them. The same steps as `read_lines` in ml/ocr/read_medicine.py.
///
/// The line finder misses lines that stand upright. So for a thing that can lie in any direction it looks twice: at the photo (0)
/// and at the photo turned by a quarter (1). A line that the OCR is not sure of is read again upside down, and the better one counts.
Future<List<TextLine>> readLines(Ocr ocr, Picture photo, {List<int> looks = const [0, 1]}) async {
  final lines = <TextLine>[], seen = [0, 0, 0, 0]; // how many texts lie in each direction
  for (final look in looks) {
    final picture = look == 0 ? photo : await compute(_turned, photo);
    for (final box in await ocr.find(picture)) {
      // A line that stands upright: the other look sees it level.
      if (box[0].distanceTo(box[3]) >= 1.5 * box[0].distanceTo(box[1])) continue;
      TextLine? best;
      for (final half in seen[look + 2] > seen[look] ? [2, 0] : [0, 2]) {
        final corners = [...box.skip(half), ...box.take(half)];
        final (text, score) = await ocr.read(picture, corners);
        if (score > (best?.score ?? 0)) {
          final sign = half == 0 ? 1.0 : -1.0; // upside down: count from the other end
          best = TextLine(text, score, look + half, [for (final dot in corners) Dot(sign * dot.x, sign * dot.y)]);
        }
        if (score >= _sureTurn) break;
      }
      if (best == null || best.score < _sureText || best.text.trim().isEmpty) continue;
      seen[best.turn]++;
      lines.add(best);
    }
  }
  return inReadingOrder(lines);
}

Picture _turned(Picture picture) => picture.quarterLeft();

/// First all upright lines, then the turned ones; in each, top to bottom and left to right.
List<TextLine> inReadingOrder(List<TextLine> given) {
  const sameLine = 10; // pixels
  final lines = [...given]..sort((a, b) => a.turn != b.turn
      ? a.turn - b.turn
      : a.down != b.down
          ? a.down.compareTo(b.down)
          : a.along.compareTo(b.along));
  for (var i = 1; i < lines.length; i++) {
    for (var j = i; j > 0; j--) {
      final a = lines[j - 1], b = lines[j];
      if (a.turn != b.turn || b.down - a.down >= sameLine || b.along >= a.along) break;
      lines[j - 1] = b;
      lines[j] = a;
    }
  }
  return lines;
}
