import 'dart:math';
import 'dart:typed_data';

/// Is something in the way? Works on a depth map: for each point of the picture, how many metres it is away.
/// The same steps as in ml/walk/path.py, where they are explained and measured.
///
///  1. Ground. On a flat ground, 1/distance changes evenly over the picture (1/z = a*x + b*y + c). The a, b, c that fit the most
///     points in the lower part of the picture are the ground. They also tell how high the phone is and how it leans.
///  2. Path. For every point we then know how high it is above the ground, how far to the side and how far ahead.
///  3. Obstacle. The nearest surface, at least as large as a hand, that is as wide as the body and between shin and head.
const _halfWidth = .4; // metres to each side of the middle
const _lowest = .25, _lowestWithoutGround = .9, _highest = 2.0; // metres above the ground
const _farthest = 6.0;
const _smallest = .02; // square metres, about the size of a hand
const _slice = .3; // an obstacle may be this deep, in metres
const _phoneHeight = 1.3; // metres: a phone held or worn at the chest
const _leastScale = .6, _mostScale = 1.5; // a "ground" that needs more correction than this is a table or a roof
const _upright = 1.5; // a wall is about as far away at its top as at its bottom, a road is not
const _tries = 200;
const _leastGround = .15; // share of the lower half that must lie on the ground

class Obstacle {
  const Obstacle(this.metres, this.x, this.y);

  final double metres;
  final double x, y; // its middle in the picture, from 0 to 1
}

class Way {
  const Way(this.obstacle, {required this.groundSeen});

  final Obstacle? obstacle;
  final bool groundSeen;

  /// Neither the ground nor an obstacle: the camera looks at the sky or is covered. Then nobody knows whether the way is free.
  bool get unknown => obstacle == null && !groundSeen;
}

/// The distances of all points, row after row. [focal] is the focal length of the camera in points of this depth map.
class DepthMap {
  const DepthMap(this.metres, this.width, this.height, this.focal);

  final Float32List metres;
  final int width, height;
  final double focal;

  double x(int column) => (column + .5 - width / 2) / focal;
  double y(int row) => (row + .5 - height / 2) / focal;
}

Way lookAhead(DepthMap map) {
  final ground = findGround(map);
  if (ground == null && !_isUpright(map)) return const Way(null, groundSeen: false);
  final (a, b, c) = ground ?? (0, 1 / _phoneHeight, 0); // in front of a wall: a phone held straight
  final length = sqrt(a * a + b * b + c * c);
  final scale = _phoneHeight * length; // the model is often wrong by the same factor everywhere, and this is the factor
  final down = (a / length, b / length, c / length);
  final flat = sqrt(1 - down.$3 * down.$3); // "forward" is where the camera looks, but level with the ground
  final forward = (-down.$3 * down.$1 / flat, -down.$3 * down.$2 / flat, flat);
  final right = (
    down.$2 * forward.$3 - down.$3 * forward.$2,
    down.$3 * forward.$1 - down.$1 * forward.$3,
    down.$1 * forward.$2 - down.$2 * forward.$1,
  );
  final low = ground == null ? _lowestWithoutGround : _lowest;

  final inWay = <(double ahead, double area, int place)>[];
  for (var row = 0; row < map.height; row++) {
    final y = map.y(row);
    for (var column = 0; column < map.width; column++) {
      final place = row * map.width + column;
      final z = map.metres[place] * scale;
      if (z <= 0) continue;
      final x = map.x(column);
      final side = z * (x * right.$1 + y * right.$2 + right.$3);
      if (side.abs() >= _halfWidth) continue;
      final high = _phoneHeight - z * (x * down.$1 + y * down.$2 + down.$3);
      if (high <= low || high >= _highest) continue;
      final ahead = z * (x * forward.$1 + y * forward.$2 + forward.$3);
      if (ahead > .2 && ahead < _farthest) inWay.add((ahead, (z / map.focal) * (z / map.focal), place));
    }
  }
  inWay.sort((p, q) => p.$1.compareTo(q.$1));

  // Move a slice away from the user until the surface in it is large enough.
  var area = 0.0;
  for (var first = 0, end = 0; first < inWay.length; first++) {
    while (end < inWay.length && inWay[end].$1 < inWay[first].$1 + _slice) {
      area += inWay[end++].$2;
    }
    if (area >= _smallest) {
      var x = 0, y = 0;
      for (final (_, _, place) in inWay.getRange(first, end)) {
        x += place % map.width;
        y += place ~/ map.width;
      }
      final count = end - first;
      return Way(Obstacle(inWay[first].$1, (x / count + .5) / map.width, (y / count + .5) / map.height), groundSeen: ground != null);
    }
    area -= inWay[first].$2;
  }
  return Way(null, groundSeen: ground != null);
}

/// The plane of the ground, as a, b, c in 1/z = a*x + b*y + c. null when it is not in the picture.
(double, double, double)? findGround(DepthMap map) {
  final step = max(1, map.height ~/ 60); // a few thousand points of the lower half are enough
  final points = <(double x, double y, double z)>[];
  var total = 0;
  for (var row = map.height ~/ 2; row < map.height; row += step) {
    for (var column = 0; column < map.width; column += step) {
      total++;
      final z = map.metres[row * map.width + column];
      if (z > 0 && z < 15) points.add((map.x(column), map.y(row), z));
    }
  }
  if (points.length < 50) return null;

  // Try planes through three points, and keep the one with the most points on it.
  (double, double, double)? best;
  var most = 0, number = 1;
  int pick() {
    number = (number * 1103515245 + 12345) % 0x80000000; // made-up numbers, always the same ones
    return (number >> 8) % points.length;
  }

  for (var i = 0; i < _tries; i++) {
    final p = points[pick()], q = points[pick()], r = points[pick()];
    final plane = _solve([p.$1, p.$2, 1, q.$1, q.$2, 1, r.$1, r.$2, 1], [1 / p.$3, 1 / q.$3, 1 / r.$3]);
    if (plane == null || !_possible(plane)) continue;
    final on = points.where((point) => _isOn(plane, point)).length;
    if (on > most) (best, most) = (plane, on);
  }
  if (best == null || most < _leastGround * total) return null;

  // The best plane through all points on it: z * (a*x + b*y + c) should be 1 everywhere.
  final m = List.filled(9, 0.0), v = List.filled(3, 0.0);
  for (final point in points) {
    if (!_isOn(best, point)) continue;
    final row = [point.$1 * point.$3, point.$2 * point.$3, point.$3];
    for (var i = 0; i < 3; i++) {
      v[i] += row[i];
      for (var j = 0; j < 3; j++) {
        m[i * 3 + j] += row[i] * row[j];
      }
    }
  }
  final plane = _solve(m, v);
  return plane != null && _possible(plane) ? plane : null;
}

/// Could this be the ground below a phone at the chest, leaning at most 50 degrees forward and 25 to the side?
bool _possible((double, double, double) plane) {
  final (a, b, c) = plane;
  final length = sqrt(a * a + b * b + c * c), scale = _phoneHeight * length;
  return scale >= _leastScale && scale <= _mostScale && b / length > .64 && a.abs() / length < .42;
}

bool _isOn((double, double, double) plane, (double, double, double) point) {
  final (a, b, c) = plane;
  final (x, y, z) = point;
  return (1 - z * (a * x + b * y + c)).abs() / sqrt(a * a + b * b + c * c) < .04 + .02 * z;
}

/// Three equations with three unknowns (Cramer's rule). [m] holds the rows one after the other.
(double, double, double)? _solve(List<double> m, List<double> v) {
  double size(List<double> m) =>
      m[0] * (m[4] * m[8] - m[5] * m[7]) - m[1] * (m[3] * m[8] - m[5] * m[6]) + m[2] * (m[3] * m[7] - m[4] * m[6]);
  final whole = size(m);
  if (whole.abs() < 1e-9) return null;
  double part(int column) => size([for (var i = 0; i < 9; i++) i % 3 == column ? v[i ~/ 3] : m[i]]) / whole;
  return (part(0), part(1), part(2));
}

/// Is the middle of the picture a wall, and not a road that was not recognised as the ground?
bool _isUpright(DepthMap map) {
  double middle(int from, int to) {
    final third = map.width ~/ 3;
    final some = [
      for (var row = from; row < to; row++)
        for (var column = third; column < map.width - third; column++)
          if (map.metres[row * map.width + column] > 0) map.metres[row * map.width + column],
    ]..sort();
    return some.isEmpty ? 0 : some[some.length ~/ 2];
  }

  final top = middle(map.height * 3 ~/ 10, map.height ~/ 2), bottom = middle(map.height * 8 ~/ 10, map.height);
  return top > 0 && top < _upright * bottom;
}
