import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../ocr/lines.dart';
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

/// The same steps as ml/ocr/read_medicine.py, where they were tested. A strip can lie in any direction, and its expiry stamp is
/// often turned, so [readLines] looks twice.
class OnDeviceMedicineReader implements MedicineReader {
  OnDeviceMedicineReader(this._models);

  final Models _models;
  Ocr? _ocr;
  MedicineMatcher? _names;

  static const _longSide = 1600; // pixels, as in our tests

  @override
  Future<bool> prepare() async {
    _ocr = await Ocr.load(_models);
    if (_ocr == null) return false;
    if (_names != null) return true;
    final lists = [for (final name in ['ingredients', 'brands']) await rootBundle.loadString('assets/medicine/$name.txt', cache: false)];
    _names = await compute(_matcher, (lists[0], lists[1])); // 180,000 names
    return true;
  }

  static MedicineMatcher _matcher((String, String) lists) => MedicineMatcher(lists.$1, lists.$2);

  @override
  Future<MedicineAnswer?> read(File photo) async {
    final lines = await readLines(_ocr!, await Picture.open(await photo.readAsBytes(), most: _longSide));
    final medicine = _names!.find([for (final line in lines) line.text]);
    final expiry = findExpiry([for (final line in lines) (line.text, line.score)]);
    return medicine == null && expiry == null ? null : MedicineAnswer(medicine, expiry);
  }
}
