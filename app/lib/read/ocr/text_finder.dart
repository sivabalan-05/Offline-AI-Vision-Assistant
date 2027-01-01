import 'dart:math';
import 'dart:typed_data';

import '../picture.dart';

/// Finds the lines of text in a picture: the first half of PaddleOCR (PP-OCRv5 mobile), with its own limits.
/// The model answers with a map: how likely each point belongs to a text.
const textFinderModel = 'ocr_find';
const _likely = .3; // points above this belong to a text
const _sure = .6; // a whole text needs this on average
const _grow = 1.5; // the model marks only the middle of the letters, so the box is made larger
const _smallest = 3;

typedef Dot = Point<double>;

/// The picture for the model. Its sides must be multiples of 32.
(Float32List, List<int>) textFinderInput(Picture picture) {
  int fit(int side) => max(32, (side / 32).round() * 32);
  final width = fit(picture.width), height = fit(picture.height);
  const mean = [.485, .456, .406], spread = [.229, .224, .225];
  final values = Float32List(3 * width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final fromX = (x + .5) * picture.width / width - .5, fromY = (y + .5) * picture.height / height - .5;
      for (var c = 0; c < 3; c++) {
        values[(c * height + y) * width + x] = (picture.at(fromX, fromY, 2 - c) / 255 - mean[c]) / spread[c]; // blue first
      }
    }
  }
  return (values, [1, 3, height, width]);
}

/// The four corners of every text, in pixels of the picture and in reading order.
List<List<Dot>> textBoxes(List<double> map, int width, int height, Picture picture) {
  final boxes = <List<Dot>>[];
  for (final group in _groups(map, width, height)) {
    final box = _smallestBox(group);
    if (_shortSide(box) < _smallest || _average(map, width, height, box) < _sure) continue;
    final large = _larger(box);
    if (_shortSide(large) < _smallest + 2) continue;
    boxes.add([
      for (final dot in _inOrder(large))
        Dot((dot.x * picture.width / width).round().clamp(0, picture.width).toDouble(),
            (dot.y * picture.height / height).round().clamp(0, picture.height).toDouble()),
    ]);
  }
  boxes.sort((a, b) => a[0].y != b[0].y ? a[0].y.compareTo(b[0].y) : a[0].x.compareTo(b[0].x));
  // Texts at almost the same height are one line: the left one comes first.
  for (var i = 1; i < boxes.length; i++) {
    for (var j = i; j > 0 && (boxes[j][0].y - boxes[j - 1][0].y).abs() < 10 && boxes[j][0].x < boxes[j - 1][0].x; j--) {
      final left = boxes[j];
      boxes[j] = boxes[j - 1];
      boxes[j - 1] = left;
    }
  }
  return boxes;
}

/// Points that touch each other are one group. Only the first and last point of each row are kept: enough for its outline.
Iterable<List<Dot>> _groups(List<double> map, int width, int height) sync* {
  final seen = Uint8List(width * height);
  for (var start = 0; start < seen.length; start++) {
    if (seen[start] == 1 || map[start] <= _likely) continue;
    final first = <int, int>{}, last = <int, int>{}, todo = [start];
    seen[start] = 1;
    while (todo.isNotEmpty) {
      final here = todo.removeLast(), x = here % width, y = here ~/ width;
      first[y] = min(first[y] ?? x, x);
      last[y] = max(last[y] ?? x, x);
      for (var ny = max(0, y - 1); ny <= min(height - 1, y + 1); ny++) {
        for (var nx = max(0, x - 1); nx <= min(width - 1, x + 1); nx++) {
          final next = ny * width + nx;
          if (seen[next] == 1 || map[next] <= _likely) continue;
          seen[next] = 1;
          todo.add(next);
        }
      }
    }
    yield [
      for (final MapEntry(key: y, value: x) in first.entries) Dot(x.toDouble(), y.toDouble()),
      for (final MapEntry(key: y, value: x) in last.entries) Dot(x.toDouble(), y.toDouble()),
    ];
  }
}

/// The smallest turned rectangle around the points. One of its sides always lies on the outline.
List<Dot> _smallestBox(List<Dot> points) {
  final outline = _outline(points);
  var smallest = double.infinity;
  var best = <Dot>[];
  for (var i = 0; i < outline.length; i++) {
    final side = outline[(i + 1) % outline.length] - outline[i];
    final length = side.magnitude;
    final along = length == 0 ? const Dot(1, 0) : side * (1 / length), across = Dot(-along.y, along.x);
    final a = [for (final p in outline) p.x * along.x + p.y * along.y], b = [for (final p in outline) p.x * across.x + p.y * across.y];
    final (a0, a1, b0, b1) = (a.reduce(min), a.reduce(max), b.reduce(min), b.reduce(max));
    if ((a1 - a0) * (b1 - b0) >= smallest) continue;
    smallest = (a1 - a0) * (b1 - b0);
    best = [for (final (u, v) in [(a0, b0), (a1, b0), (a1, b1), (a0, b1)]) along * u + across * v];
  }
  return best;
}

/// The outline of the points, as a rubber band around them would lie.
List<Dot> _outline(List<Dot> points) {
  final sorted = points.toSet().toList()..sort((a, b) => a.x != b.x ? a.x.compareTo(b.x) : a.y.compareTo(b.y));
  if (sorted.length < 3) return sorted;
  List<Dot> half(Iterable<Dot> dots) {
    final band = <Dot>[];
    for (final p in dots) {
      while (band.length > 1) {
        final a = band[band.length - 2], b = band.last;
        if ((b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x) > 0) break;
        band.removeLast();
      }
      band.add(p);
    }
    return band..removeLast();
  }

  return [...half(sorted), ...half(sorted.reversed)];
}

double _shortSide(List<Dot> box) => min(box[0].distanceTo(box[1]), box[1].distanceTo(box[2]));

/// How sure the model is, on average, inside the box.
double _average(List<double> map, int width, int height, List<Dot> box) {
  final xs = box.map((p) => p.x), ys = box.map((p) => p.y);
  final along = box[1] - box[0], across = box[3] - box[0];
  final w = along.magnitude, h = across.magnitude;
  var sum = 0.0, count = 0;
  for (var y = max(0, ys.reduce(min).floor()); y <= min(height - 1, ys.reduce(max).ceil()); y++) {
    for (var x = max(0, xs.reduce(min).floor()); x <= min(width - 1, xs.reduce(max).ceil()); x++) {
      final dx = x - box[0].x, dy = y - box[0].y;
      final u = dx * along.x + dy * along.y, v = dx * across.x + dy * across.y;
      if (u < -.5 * w || u > (w + .5) * w || v < -.5 * h || v > (h + .5) * h) continue;
      sum += map[y * width + x];
      count++;
    }
  }
  return count == 0 ? 0 : sum / count;
}

/// The same box, larger on all four sides.
List<Dot> _larger(List<Dot> box) {
  final w = box[0].distanceTo(box[1]), h = box[1].distanceTo(box[2]);
  final by = w * h * _grow / (2 * (w + h));
  final along = (box[1] - box[0]) * (by / w), across = (box[3] - box[0]) * (by / h);
  return [box[0] - along - across, box[1] + along - across, box[2] + along + across, box[3] - along + across];
}

/// Top left, top right, bottom right, bottom left.
List<Dot> _inOrder(List<Dot> box) {
  final [a, b, c, d] = [...box]..sort((p, q) => p.x.compareTo(q.x));
  final (topLeft, bottomLeft) = b.y > a.y ? (a, b) : (b, a);
  final (topRight, bottomRight) = d.y > c.y ? (c, d) : (d, c);
  return [topLeft, topRight, bottomRight, bottomLeft];
}
