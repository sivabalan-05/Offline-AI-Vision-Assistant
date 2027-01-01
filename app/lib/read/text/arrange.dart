import 'dart:math';

import '../bus/place_match.dart' show clean;
import '../ocr/lines.dart';
import 'roman.dart';

/// What stands on a sign: its rows in the order in which they are said, and whether something large could not be read.
class SignText {
  const SignText(this.rows, {this.missing = false});

  final List<String> rows;
  final bool missing;
}

// The same limits as in ml/ocr/read_text.py, where they were measured.
const _sureTamil = .92, _sureEnglish = .95;
const _sameSize = 2.0; // texts in one row or block: the letters of one are at most so many times larger
const _wordGap = 1.0; // largest gap between two words in a row, in letter heights
const _rowGap = 1.0; // largest gap between two rows in a block, in letter heights
const _small = .25; // rows with letters smaller than this part of the largest ones are left out

/// Words side by side become a row, rows under each other become a block. The block with the largest letters is said first:
/// on a sign that is the name or the warning. Texts that the OCR is not sure of are never said.
SignText arrange(List<TextLine> lines) {
  final sure = lines.where(_isSure).toList();
  if (sure.isEmpty) return SignText(const [], missing: lines.isNotEmpty);
  final turns = [0, 0, 0, 0];
  for (final line in sure) {
    turns[line.turn]++;
  }
  // Texts that lie the other way round are mistakes. If two directions are equal, the first text decides.
  final turn = sure.map((line) => line.turn).firstWhere((turn) => turns[turn] == turns.reduce(max));
  final rows = _rows(_level([for (final line in sure) if (line.turn == turn) line]));
  final largest = rows.map((row) => row.high).reduce(max);
  rows.removeWhere((row) => row.high < _small * largest);
  final unsure = [for (final line in lines) if (line.turn == turn && !_isSure(line) && _hasWord(line)) line];
  return SignText([for (final block in _blocks(rows)) for (final row in block) row.text],
      missing: unsure.isNotEmpty && _level(unsure).any((box) => box.high >= .5 * largest));
}

/// A single letter is usually a stain or a part of a picture. A single digit can matter: "To carry 4 tonnes".
bool _hasWord(TextLine line) {
  final letters = clean(line.text);
  return letters.length > 1 || RegExp(r'^\d$').hasMatch(letters);
}

bool _isSure(TextLine line) => _hasWord(line) && line.score >= (isTamil(line.text) ? _sureTamil : _sureEnglish);

/// A text or a row with its place. [high] is the height of its letters.
class _Box {
  _Box(this.text, this.left, this.top, this.right, this.bottom) : high = bottom - top;

  String text;
  double left, top, right, bottom, high;

  bool sameSize(_Box other) => max(high, other.high) <= _sameSize * min(high, other.high);

  void add(_Box word) {
    text = '$text ${word.text}';
    left = min(left, word.left);
    top = min(top, word.top);
    right = max(right, word.right);
    bottom = max(bottom, word.bottom);
    high = max(high, word.high);
  }
}

/// The texts as level boxes: if the sign leans in the photo, all places are turned by the middle angle of the texts.
List<_Box> _level(List<TextLine> lines) {
  final leans = [for (final TextLine(corners: [a, b, _, _]) in lines) atan2(b.y - a.y, b.x - a.x)]..sort();
  final half = leans.length ~/ 2;
  final lean = leans.length.isOdd ? leans[half] : (leans[half - 1] + leans[half]) / 2;
  return [
    for (final TextLine(:text, :corners) in lines)
      () {
        final x = corners.fold(0.0, (sum, dot) => sum + dot.x) / 4, y = corners.fold(0.0, (sum, dot) => sum + dot.y) / 4;
        final along = x * cos(lean) + y * sin(lean), down = y * cos(lean) - x * sin(lean);
        final w = corners[0].distanceTo(corners[1]) / 2, h = corners[0].distanceTo(corners[3]) / 2;
        return _Box(text.trim(), along - w, down - h, along + w, down + h);
      }(),
  ];
}

/// Joins words that stand side by side.
List<_Box> _rows(List<_Box> words) {
  final rows = <_Box>[];
  for (final word in _sorted(words, (box) => box.left)) {
    final row = rows.where((row) {
      final level = (row.top + row.bottom - word.top - word.bottom).abs() / 2 < .5 * min(row.high, word.high);
      return level && row.sameSize(word) && word.left - row.right < _wordGap * max(row.high, word.high);
    }).firstOrNull;
    row == null ? rows.add(word) : row.add(word);
  }
  return rows;
}

/// Joins rows that stand under each other. The block with the largest letters comes first.
List<List<_Box>> _blocks(List<_Box> rows) {
  final blocks = <List<_Box>>[];
  for (final row in _sorted(rows, (box) => box.top)) {
    final block = blocks.where((block) {
      final last = block.last;
      final under = row.top - last.bottom < _rowGap * max(row.high, last.high);
      return under && last.sameSize(row) && min(last.right, row.right) > max(last.left, row.left);
    }).firstOrNull;
    block == null ? blocks.add([row]) : block.add(row);
  }
  return _sorted(blocks, (block) => -block.map((row) => row.high).reduce(max));
}

/// Sorted by a number. Equal ones keep their order, as in Python.
List<T> _sorted<T>(List<T> given, double Function(T) by) {
  final places = [for (final (i, item) in given.indexed) (by(item), i, item)]
    ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2 - b.$2);
  return [for (final (_, _, item) in places) item];
}
