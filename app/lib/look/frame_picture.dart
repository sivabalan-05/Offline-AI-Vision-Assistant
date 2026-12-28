import 'dart:typed_data';

import 'package:camera/camera.dart';

import '../read/picture.dart';

/// A copy of one camera frame, so that it can be worked on while the camera goes on.
class FrameCopy {
  FrameCopy({required this.width, required this.height, required this.planes, required this.rowBytes, required this.stepBytes,
      this.quarters = 0});

  FrameCopy.of(CameraImage image, {required this.quarters})
      : width = image.width,
        height = image.height,
        planes = [for (final p in image.planes) Uint8List.fromList(p.bytes)],
        rowBytes = [for (final p in image.planes) p.bytesPerRow],
        stepBytes = [for (final p in image.planes) p.bytesPerPixel ?? (image.planes.length == 1 ? 4 : 1)];

  final int width, height;

  /// One plane: blue, green, red and an empty byte for each point (iPhone, Windows).
  /// Three planes: brightness, and two colour planes of half the size (Android).
  final List<Uint8List> planes;
  final List<int> rowBytes, stepBytes;

  /// How often the frame must be turned clockwise to stand upright.
  final int quarters;
}

/// The frame as an upright picture in half the size, which is all that the board finder needs.
Picture framePicture(FrameCopy frame) {
  final wide = frame.width ~/ 2, high = frame.height ~/ 2;
  final onSide = frame.quarters.isOdd;
  final picture = Picture(onSide ? high : wide, onSide ? wide : high);
  int byte(int plane, int x, int y) => frame.planes[plane][y * frame.rowBytes[plane] + x * frame.stepBytes[plane]];
  for (var y = 0; y < high; y++) {
    for (var x = 0; x < wide; x++) {
      final (toX, toY) = switch (frame.quarters % 4) {
        1 => (high - 1 - y, x),
        2 => (wide - 1 - x, high - 1 - y),
        3 => (y, wide - 1 - x),
        _ => (x, y),
      };
      final to = (toY * picture.width + toX) * 3;
      if (frame.planes.length == 1) {
        final from = y * 2 * frame.rowBytes[0] + x * 2 * frame.stepBytes[0];
        for (var c = 0; c < 3; c++) {
          picture.bytes[to + c] = frame.planes[0][from + 2 - c];
        }
        continue;
      }
      final light = byte(0, x * 2, y * 2), blue = byte(1, x, y) - 128, red = byte(2, x, y) - 128;
      picture.bytes[to] = (light + 1.402 * red).round().clamp(0, 255);
      picture.bytes[to + 1] = (light - .344 * blue - .714 * red).round().clamp(0, 255);
      picture.bytes[to + 2] = (light + 1.772 * blue).round().clamp(0, 255);
    }
  }
  return picture;
}
