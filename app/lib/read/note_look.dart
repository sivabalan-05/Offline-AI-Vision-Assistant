import 'package:flutter/painting.dart';

import '../design/palette.dart';

/// How a rupee note looks and feels: its colour, and the raised lines that RBI prints on the
/// left and right edge so that blind people can tell the notes apart by touch.
class NoteLook {
  const NoteLook(this.colour, this.ink, this.lines, {this.circles = false});

  final Color colour;
  final Color ink;

  /// Raised lines on each edge (0 on the small notes).
  final int lines;

  /// Only the 200 rupee note has two circles between its lines.
  final bool circles;

  static const _all = {
    10: NoteLook(Color(0xFF6B3F24), paper, 0),
    20: NoteLook(Color(0xFFC8D145), brinjal, 0),
    50: NoteLook(Color(0xFF3DB8E3), brinjal, 0),
    100: NoteLook(Color(0xFFBBA7E0), brinjal, 4),
    200: NoteLook(Color(0xFFFFAB2E), brinjal, 4, circles: true),
    500: NoteLook(Color(0xFFB4B2A2), brinjal, 5),
    2000: NoteLook(Color(0xFFB0186F), paper, 7),
  };

  static NoteLook of(int value) => _all[value]!;
}
