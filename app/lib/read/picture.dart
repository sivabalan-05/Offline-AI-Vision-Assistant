import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// A photo as plain bytes: red, green, blue for each point, row after row.
class Picture {
  Picture(this.width, this.height, [Uint8List? bytes]) : bytes = bytes ?? Uint8List(width * height * 3);

  final int width, height;
  final Uint8List bytes;

  /// Opens a photo file and turns it upright.
  factory Picture.open(Uint8List file) {
    final decoded = img.decodeImage(file);
    if (decoded == null) throw const FormatException('The photo could not be opened');
    final upright = img.bakeOrientation(decoded).convert(format: img.Format.uint8, numChannels: 3);
    return Picture(upright.width, upright.height, upright.getBytes(order: img.ChannelOrder.rgb));
  }

  Picture crop(int left, int top, int right, int bottom) {
    final piece = Picture(right - left, bottom - top);
    for (var y = 0; y < piece.height; y++) {
      final from = ((top + y) * width + left) * 3;
      piece.bytes.setRange(y * piece.width * 3, (y + 1) * piece.width * 3, bytes, from);
    }
    return piece;
  }

  /// The same picture, made smaller if its longer side has more than [most] pixels.
  Picture within(int most) {
    final long = max(width, height);
    return long <= most ? this : resize((width * most / long).round(), (height * most / long).round(), cubic: true);
  }

  /// Turned by a quarter to the left: the right edge becomes the top edge.
  Picture quarterLeft() {
    final turned = Picture(height, width);
    for (var y = 0; y < width; y++) {
      for (var x = 0; x < height; x++) {
        final from = (x * width + width - 1 - y) * 3, to = (y * height + x) * 3;
        turned.bytes[to] = bytes[from];
        turned.bytes[to + 1] = bytes[from + 1];
        turned.bytes[to + 2] = bytes[from + 2];
      }
    }
    return turned;
  }

  /// Changes the size as Pillow does in Python, so that the models see the same picture as in our tests.
  /// When it shrinks, every point is an average of all points it covers.
  Picture resize(int toWidth, int toHeight, {bool cubic = false}) {
    final wide = _weights(width, toWidth, cubic), high = _weights(height, toHeight, cubic);
    final between = Float32List(toWidth * height * 3); // first the width, then the height
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < toWidth; x++) {
        final (first, weights) = wide[x];
        for (var c = 0; c < 3; c++) {
          var sum = 0.0;
          for (var i = 0; i < weights.length; i++) {
            sum += weights[i] * bytes[(y * width + first + i) * 3 + c];
          }
          between[(y * toWidth + x) * 3 + c] = sum;
        }
      }
    }
    final result = Picture(toWidth, toHeight);
    for (var y = 0; y < toHeight; y++) {
      final (first, weights) = high[y];
      for (var x = 0; x < toWidth * 3; x++) {
        var sum = 0.0;
        for (var i = 0; i < weights.length; i++) {
          sum += weights[i] * between[(first + i) * toWidth * 3 + x];
        }
        result.bytes[y * toWidth * 3 + x] = sum.round().clamp(0, 255);
      }
    }
    return result;
  }

  /// One colour (0, 1, 2) between the points, for turned text.
  double at(double x, double y, int colour) {
    final cx = x.clamp(0.0, width - 1.0), cy = y.clamp(0.0, height - 1.0);
    final left = cx.floor(), top = cy.floor();
    final right = min(left + 1, width - 1), bottom = min(top + 1, height - 1);
    final fx = cx - left, fy = cy - top;
    double point(int px, int py) => bytes[(py * width + px) * 3 + colour].toDouble();
    return (point(left, top) * (1 - fx) + point(right, top) * fx) * (1 - fy) +
        (point(left, bottom) * (1 - fx) + point(right, bottom) * fx) * fy;
  }
}

/// For every new point: the first old point it looks at, and how much each of the following ones counts.
List<(int, List<double>)> _weights(int from, int to, bool cubic) {
  final scale = from / to, spread = max(1.0, scale);
  final reach = (cubic ? 2.0 : 1.0) * spread;
  double weight(double distance) {
    final d = distance.abs();
    if (!cubic) return d < 1 ? 1 - d : 0;
    if (d < 1) return (1.5 * d - 2.5) * d * d + 1;
    return d < 2 ? ((-.5 * d + 2.5) * d - 4) * d + 2 : 0;
  }

  return [
    for (var i = 0; i < to; i++)
      () {
        final centre = (i + .5) * scale;
        final first = max(0, (centre - reach + .5).floor()), last = min(from, (centre + reach + .5).floor());
        final weights = [for (var p = first; p < last; p++) weight((p + .5 - centre) / spread)];
        final sum = weights.fold(0.0, (a, b) => a + b);
        return (first, [for (final w in weights) w / sum]);
      }(),
  ];
}
