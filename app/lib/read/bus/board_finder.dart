import 'dart:math';
import 'dart:typed_data';

import '../picture.dart';

/// Finds the route boards of a bus. The same steps as in ml/detect/find_board.py.
const boardModel = 'bus_board_yolo26n';
const _side = 640; // the model sees a square picture of this size
const boardSure = .45; // lowest score that counts as a board, chosen on our validation photos
const _same = .5; // boxes that overlap this much are around the same board
const _margin = .25; // a little of the bus around the board, in board heights
const _readable = 640; // small cut-outs are enlarged until their long side has this many pixels

class Board {
  const Board(this.left, this.top, this.right, this.bottom, this.score);

  final double left, top, right, bottom, score;

  /// Shared area divided by the area both cover together (0 = apart, 1 = the same box).
  double overlap(Board other) {
    final width = min(right, other.right) - max(left, other.left);
    final height = min(bottom, other.bottom) - max(top, other.top);
    if (width <= 0 || height <= 0) return 0;
    final shared = width * height;
    return shared / ((right - left) * (bottom - top) + (other.right - other.left) * (other.bottom - other.top) - shared);
  }
}

/// The photo in the middle of a grey square, as the model wants it.
class BoardInput {
  BoardInput._(this.values, this.scale, this.left, this.top, this.width, this.height);

  factory BoardInput(Picture photo) {
    final scale = min(_side / photo.width, _side / photo.height);
    final small = photo.resize((photo.width * scale).round(), (photo.height * scale).round());
    final left = (_side - small.width) ~/ 2, top = (_side - small.height) ~/ 2;
    final values = Float32List(3 * _side * _side)..fillRange(0, 3 * _side * _side, 114 / 255);
    for (var y = 0; y < small.height; y++) {
      for (var x = 0; x < small.width; x++) {
        for (var c = 0; c < 3; c++) {
          values[(c * _side + top + y) * _side + left + x] = small.bytes[(y * small.width + x) * 3 + c] / 255;
        }
      }
    }
    return BoardInput._(values, scale, left, top, photo.width, photo.height);
  }

  static const shape = [1, 3, _side, _side];
  final Float32List values;
  final double scale;
  final int left, top, width, height;

  /// The boards in pixels of the photo, best first. The answer has one column for each of thousands of
  /// candidates, with five rows: centre x, centre y, width, height, score.
  List<Board> boards(List<double> answer) {
    final count = answer.length ~/ 5;
    final sure = [for (var i = 0; i < count; i++) if (answer[4 * count + i] >= boardSure) i]
      ..sort((a, b) => answer[4 * count + b].compareTo(answer[4 * count + a]));
    final found = <Board>[];
    for (final i in sure) {
      final [x, y, w, h, score] = [for (var row = 0; row < 5; row++) answer[row * count + i]];
      final board = Board(max(0, (x - w / 2 - left) / scale), max(0, (y - h / 2 - top) / scale),
          min(width.toDouble(), (x + w / 2 - left) / scale), min(height.toDouble(), (y + h / 2 - top) / scale), score);
      if (found.every((better) => board.overlap(better) < _same)) found.add(board);
    }
    return found;
  }
}

Picture cutOut(Picture photo, Board board) {
  final margin = _margin * (board.bottom - board.top);
  final piece = photo.crop(max(0, board.left - margin).round(), max(0, board.top - margin).round(),
      min(photo.width, board.right + margin).round(), min(photo.height, board.bottom + margin).round());
  final larger = _readable / max(piece.width, piece.height);
  if (larger <= 1) return piece;
  return piece.resize((piece.width * larger).round(), (piece.height * larger).round(), cubic: true);
}
