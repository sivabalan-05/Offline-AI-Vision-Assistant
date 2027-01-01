import 'dart:io';

import '../models.dart';
import '../ocr/lines.dart';
import '../ocr/ocr.dart';
import '../picture.dart';
import 'arrange.dart';

/// Reads signs, notices and papers in Tamil and English on the device itself, without internet.
abstract class SignReader {
  /// Loads the models. Returns false if one is not inside the app.
  Future<bool> prepare();

  /// null when nothing could be read for sure.
  Future<SignText?> read(File photo);
}

/// The same steps as ml/ocr/read_text.py, where they were tested.
class OnDeviceSignReader implements SignReader {
  OnDeviceSignReader(this._models);

  final Models _models;
  Ocr? _ocr;

  static const _longSide = 1600; // pixels, as in our tests

  @override
  Future<bool> prepare() async => (_ocr ??= await Ocr.load(_models)) != null;

  @override
  Future<SignText?> read(File photo) async {
    final picture = await Picture.open(await photo.readAsBytes(), most: _longSide);
    for (final look in [0, 1]) {
      // Signs hang upright. Only if nothing is found, the paper may lie on its side.
      final answer = arrange(await readLines(_ocr!, picture, looks: [look]));
      if (answer.rows.isNotEmpty) return answer;
    }
    return null;
  }
}
