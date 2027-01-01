import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../ocr/ocr.dart';
import '../picture.dart';
import 'expiry.dart';
import 'medicine_match.dart';

/// What stands on a medicine strip. Each part is null when we are not sure of it.
class MedicineAnswer {
  const MedicineAnswer(this.medicine, this.expiry);

  final Medicine? medicine;
  final Expiry? expiry;
}

/// Reads the name and the expiry date of a medicine on the device itself, without internet.
abstract class MedicineReader {
  /// Loads the models and the lists of names. Returns false if a model is not inside the app.
  Future<bool> prepare();

  /// null when nothing could be read for sure.
  Future<MedicineAnswer?> read(File photo);
}

/// One line of text on the strip.
class StripLine {
  const StripLine(this.text, this.score, this.turn, this.down, this.along);

  final String text;
  final double score;
  final int turn; // how the text lies: 0 upright, 1 reads downwards, 2 upside down, 3 reads upwards
  final double down, along; // where it starts, in the direction of reading
}

/// The same steps as ml/ocr/read_medicine.py, where they were tested.
///
/// A strip can lie in any direction, and its expiry stamp is often turned. The line finder misses lines that stand upright, so
/// it looks twice: at the photo and at the photo turned by a quarter. A line that the OCR is not sure of is read again upside
/// down, and the better reading counts.
class OnDeviceMedicineReader implements MedicineReader {
  OnDeviceMedicineReader(this._models);

  final Models _models;
  Ocr? _ocr;
  MedicineMatcher? _names;

  static const _longSide = 1600; // pixels, as in our tests
  static const _sureText = .7; // lines with a lower score are dropped
  static const _sureTurn = .95; // with this score the line is not read a second time

  @override
  Future<bool> prepare() async {
    if (!await _models.load(Ocr.models)) return false;
    if (_names != null) return true;
    final lists = [for (final name in ['ingredients', 'brands']) await rootBundle.loadString('assets/medicine/$name.txt', cache: false)];
    final letters = (jsonDecode(await rootBundle.loadString('assets/bus/bus.json')) as Map<String, dynamic>)['letters'] as List;
    _ocr = Ocr(_models, letters.cast<String>());
    _names = await compute(_matcher, (lists[0], lists[1])); // 180,000 names
    return true;
  }

  static MedicineMatcher _matcher((String, String) lists) => MedicineMatcher(lists.$1, lists.$2);
  static Picture _open(Uint8List file) => Picture.open(file).within(_longSide);
  static Picture _turned(Picture picture) => picture.quarterLeft();

  @override
  Future<MedicineAnswer?> read(File photo) async {
    final lines = await readLines(await compute(_open, await photo.readAsBytes()));
    final medicine = _names!.find([for (final line in lines) line.text]);
    final expiry = findExpiry([for (final line in lines) (line.text, line.score)]);
    return medicine == null && expiry == null ? null : MedicineAnswer(medicine, expiry);
  }

  /// All lines of text, in the order in which a person reads them.
  Future<List<StripLine>> readLines(Picture photo) async {
    final lines = <StripLine>[], seen = [0, 0, 0, 0]; // how many texts lie in each direction
    for (final look in [0, 1]) {
      final picture = look == 0 ? photo : await compute(_turned, photo);
      for (final box in await _ocr!.find(picture)) {
        // A line that stands upright: the other look sees it level.
        if (box[0].distanceTo(box[3]) >= 1.5 * box[0].distanceTo(box[1])) continue;
        StripLine? best;
        for (final half in seen[look + 2] > seen[look] ? [2, 0] : [0, 2]) {
          final corners = [...box.skip(half), ...box.take(half)];
          final (text, score) = await _ocr!.read(picture, corners);
          if (score > (best?.score ?? 0)) {
            final sign = half == 0 ? 1 : -1;
            best = StripLine(text, score, look + half, sign * corners[0].y, sign * corners[0].x);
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
}

/// First all upright lines, then the turned ones; in each, top to bottom and left to right.
List<StripLine> inReadingOrder(List<StripLine> given) {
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
