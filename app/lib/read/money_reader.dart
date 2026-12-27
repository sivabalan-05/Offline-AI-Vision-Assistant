import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import 'note_model.dart';

/// Reads the value of a rupee note on the device itself, without internet.
abstract class MoneyReader {
  /// Loads the model. Returns false if it is not inside the app.
  Future<bool> prepare();
  Future<int?> read(File photo);
}

class OnnxMoneyReader implements MoneyReader {
  static const _model = 'assets/models/currency_mobilenet.onnx';
  OrtSession? _session;

  @override
  Future<bool> prepare() async {
    try {
      _session ??= await OnnxRuntime().createSessionFromAsset(_model);
      return true;
    } catch (e) {
      debugPrint('Money model not loaded: $e');
      return false;
    }
  }

  @override
  Future<int?> read(File photo) async {
    final input = await compute(toModelInput, await photo.readAsBytes()); // off the main thread, so speech stays smooth
    final tensor = await OrtValue.fromList(input, [1, 3, 224, 224]);
    try {
      final output = (await _session!.run({'photo': tensor})).values.first;
      final chances = [for (final v in await output.asFlattenedList()) (v as num).toDouble()];
      await output.dispose();
      return noteFrom(chances);
    } finally {
      await tensor.dispose();
    }
  }
}
