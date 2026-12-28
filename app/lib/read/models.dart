import 'package:flutter/foundation.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

/// Runs the models in assets/models/ on the device itself. Tests use their own version.
abstract class Models {
  /// Returns false if a model is not inside the app.
  Future<bool> load(List<String> names);

  /// One picture in, one table of numbers out, with its shape.
  Future<(List<double>, List<int>)> run(String name, Float32List input, List<int> shape);
}

class OnnxModels implements Models {
  final _sessions = <String, OrtSession>{};

  @override
  Future<bool> load(List<String> names) async {
    try {
      for (final name in names) {
        _sessions[name] ??= await OnnxRuntime().createSessionFromAsset('assets/models/$name.onnx');
      }
      return true;
    } catch (e) {
      debugPrint('Model not loaded: $e');
      return false;
    }
  }

  @override
  Future<(List<double>, List<int>)> run(String name, Float32List input, List<int> shape) async {
    final session = _sessions[name]!;
    final tensor = await OrtValue.fromList(input, shape);
    try {
      final output = (await session.run({session.inputNames.first: tensor})).values.first;
      try {
        final numbers = await output.asFlattenedList();
        return (numbers is List<double> ? numbers : [for (final n in numbers) (n as num).toDouble()], output.shape);
      } finally {
        await output.dispose();
      }
    } finally {
      await tensor.dispose();
    }
  }
}
