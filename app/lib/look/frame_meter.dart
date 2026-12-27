import 'dart:typed_data';

/// What one camera frame tells us, without any AI model.
class FrameReading {
  const FrameReading({required this.light, required this.detail, required this.x, required this.y});

  /// Average brightness, 0 (black) to 1 (white).
  final double light;

  /// How much neighbouring points differ, 0 to 1. Blurry or empty pictures have little detail.
  final double detail;

  /// Where most of the detail is: -1 is the left / top edge, 0 the middle, 1 the right / bottom edge.
  final double x, y;

  /// On a computer the note moves and not the camera. A note at the top of the picture must go down.
  FrameReading get forMovingNote => FrameReading(light: light, detail: detail, x: x, y: -y);

  /// The same reading after turning the picture clockwise. Android sends its frames lying on their side.
  FrameReading turned(int quarters) => switch (quarters % 4) {
        1 => FrameReading(light: light, detail: detail, x: -y, y: x),
        2 => FrameReading(light: light, detail: detail, x: -x, y: -y),
        3 => FrameReading(light: light, detail: detail, x: y, y: -x),
        _ => this,
      };
}

/// Looks at about 80 x 80 points of the frame, so it is fast enough for weak phones.
///
/// [bytes] holds one brightness value every [step] bytes, starting at [offset].
FrameReading measure(Uint8List bytes, {required int width, required int height, required int rowBytes, int step = 1, int offset = 0}) {
  const points = 80;
  int at(int px, int py) => bytes[(py * height ~/ points) * rowBytes + (px * width ~/ points) * step + offset];

  var light = 0.0, detail = 0.0, sumX = 0.0, sumY = 0.0;
  for (var y = 0; y < points - 1; y++) {
    for (var x = 0; x < points - 1; x++) {
      final here = at(x, y);
      final change = ((here - at(x + 1, y)).abs() + (here - at(x, y + 1)).abs()) / 510;
      light += here / 255;
      detail += change;
      sumX += change * x;
      sumY += change * y;
    }
  }
  const count = (points - 1) * (points - 1);
  const middle = (points - 2) / 2;
  return FrameReading(
    light: light / count,
    detail: detail / count,
    x: detail == 0 ? 0 : (sumX / detail - middle) / middle,
    y: detail == 0 ? 0 : (sumY / detail - middle) / middle,
  );
}
