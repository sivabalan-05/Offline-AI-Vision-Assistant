import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// The answers of the model, in the order it was trained with (`CLASSES` in currency_classifier.py).
/// null is "no note in the photo".
const noteValues = <int?>[10, 20, 50, 100, 200, 500, 2000, null];

/// Below this the app says "not sure" (`SURE` in currency_classifier.py).
const sure = 0.8;

/// The note value, or null when the model is not sure or sees no note.
int? noteFrom(List<double> chances) {
  var best = 0;
  for (var i = 1; i < chances.length; i++) {
    if (chances[i] > chances[best]) best = i;
  }
  return chances[best] >= sure ? noteValues[best] : null;
}

/// Prepares a photo exactly as in training: upright, 224 x 224, normalised, colours one after another.
Float32List toModelInput(Uint8List file) {
  const side = 224;
  const mean = [0.485, 0.456, 0.406];
  const spread = [0.229, 0.224, 0.225];
  final decoded = img.decodeImage(file);
  if (decoded == null) throw const FormatException('The photo could not be opened');
  final upright = img.bakeOrientation(decoded);
  final small = img.copyResize(upright, width: side, height: side, interpolation: img.Interpolation.average);
  final input = Float32List(3 * side * side);
  for (final p in small) {
    final at = p.y * side + p.x;
    final rgb = [p.rNormalized, p.gNormalized, p.bNormalized];
    for (var c = 0; c < 3; c++) {
      input[c * side * side + at] = (rgb[c] - mean[c]) / spread[c];
    }
  }
  return input;
}
