import 'dart:math';
import 'dart:typed_data';

import '../picture.dart';
import 'text_finder.dart';

/// Reads one line of text: the second half of PaddleOCR (the Tamil and English model).
const textReaderModel = 'ocr_read_ta';
const _high = 48; // the model sees strips of this height
const _shortest = 320, _longest = 3200;

/// Straightens the text inside the four corners into a strip.
(Float32List, List<int>) textReaderInput(Picture picture, List<Dot> corners) {
  var [topLeft, topRight, bottomRight, bottomLeft] = corners;
  var wide = max(topLeft.distanceTo(topRight), bottomLeft.distanceTo(bottomRight)).floor();
  var high = max(topLeft.distanceTo(bottomLeft), topRight.distanceTo(bottomRight)).floor();
  if (high >= wide * 1.5) {
    // Written from bottom to top: turn it.
    (topLeft, topRight, bottomRight, bottomLeft) = (topRight, bottomRight, bottomLeft, topLeft);
    (wide, high) = (high, wide);
  }
  final text = min((_high * wide / max(1, high)).ceil(), _longest), width = max(_shortest, text);
  final values = Float32List(3 * _high * width); // the rest of the strip stays grey (0)
  for (var y = 0; y < _high; y++) {
    final v = (y + .5) / _high;
    final left = topLeft * (1 - v) + bottomLeft * v, right = topRight * (1 - v) + bottomRight * v;
    for (var x = 0; x < text; x++) {
      final from = left * (1 - (x + .5) / text) + right * ((x + .5) / text);
      for (var c = 0; c < 3; c++) {
        values[(c * _high + y) * width + x] = picture.at(from.x - .5, from.y - .5, 2 - c) / 127.5 - 1; // blue first
      }
    }
  }
  return (values, [1, 3, _high, width]);
}

/// The model walks along the strip and names one letter at each step, or 0 for "no new letter".
/// Also returns how sure it is on average, from 0 to 1.
(String, double) textFrom(List<double> answer, int kinds, List<String> letters) {
  final text = StringBuffer();
  var last = 0, count = 0, sum = 0.0;
  for (var step = 0; step < answer.length ~/ kinds; step++) {
    var best = 0;
    for (var k = 1; k < kinds; k++) {
      if (answer[step * kinds + k] > answer[step * kinds + best]) best = k;
    }
    if (best != 0 && best != last) {
      text.write(best <= letters.length ? letters[best - 1] : ' ');
      sum += answer[step * kinds + best];
      count++;
    }
    last = best;
  }
  return ('$text', count == 0 ? 0 : sum / count);
}
