import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../picture.dart';
import 'text_finder.dart';
import 'text_reader.dart';

/// Reads the texts in a picture with PaddleOCR on the device itself: first find the lines, then read each one.
class Ocr {
  Ocr(this._models, this._letters);

  final Models _models;
  final List<String> _letters; // all letters that the reader knows, in its own order

  static const models = [textFinderModel, textReaderModel];

  /// null if a model is not inside the app.
  static Future<Ocr?> load(Models models) async {
    if (!await models.load(Ocr.models)) return null;
    final lists = jsonDecode(await rootBundle.loadString('assets/bus/bus.json')) as Map<String, dynamic>;
    return Ocr(models, (lists['letters'] as List).cast<String>());
  }

  /// The four corners of every line of text.
  Future<List<List<Dot>>> find(Picture picture) async {
    final (input, shape) = await compute(textFinderInput, picture); // off the main thread, so speech stays smooth
    final (map, _) = await _models.run(textFinderModel, input, shape);
    return compute(_boxes, (map, shape, picture));
  }

  static List<List<Dot>> _boxes((List<double>, List<int>, Picture) x) => textBoxes(x.$1, x.$2[3], x.$2[2], x.$3);

  /// The text inside four corners, and how sure the reader is, from 0 to 1.
  Future<(String, double)> read(Picture picture, List<Dot> corners) async {
    final (strip, size) = textReaderInput(picture, corners);
    final (answer, [_, _, kinds]) = await _models.run(textReaderModel, strip, size);
    return textFrom(answer, kinds, _letters);
  }
}
