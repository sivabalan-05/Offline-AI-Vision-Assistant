import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// The two patterns of tactile paving, with the same meaning as in a railway station.
enum Tread {
  /// Long bars: the way is clear, go along them.
  bars,

  /// Round domes: stop, take care.
  domes,
}

/// A strip of tactile paving. [along] is the walking direction, so the bars point that way.
class Paving extends StatelessWidget {
  const Paving({super.key, required this.tread, required this.ground, this.along = Axis.vertical});

  final Tread tread;
  final Ground ground;
  final Axis along;

  @override
  Widget build(BuildContext context) =>
      ClipRect(child: CustomPaint(painter: _PavingPainter(tread, ground, along), size: Size.infinite));
}

class _PavingPainter extends CustomPainter {
  _PavingPainter(this.tread, this.ground, this.along);

  final Tread tread;
  final Ground ground;
  final Axis along;

  static const _pitch = 16.0; // distance between two bars or domes
  static const _tile = 64.0; // length of one tile
  static const _relief = Offset(1.5, 2);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ground.floor);
    tread == Tread.bars ? _bars(canvas, size) : _domes(canvas, size);
  }

  void _bars(Canvas canvas, Size size) {
    final across = along == Axis.vertical ? size.width : size.height;
    final length = along == Axis.vertical ? size.height : size.width;
    final count = (across / _pitch).floor().clamp(1, 1000);
    final margin = (across - count * _pitch) / 2;
    for (var i = 0; i < count; i++) {
      final middle = margin + (i + 0.5) * _pitch;
      for (var start = 0.0; start < length; start += _tile) {
        final bar = along == Axis.vertical
            ? Rect.fromLTWH(middle - 4, start + 4, 8, _tile - 8)
            : Rect.fromLTWH(start + 4, middle - 4, _tile - 8, 8);
        _raise(canvas, RRect.fromRectAndRadius(bar, const Radius.circular(4)));
      }
    }
  }

  void _domes(Canvas canvas, Size size) {
    final columns = (size.width / _pitch).floor().clamp(1, 1000);
    final rows = (size.height / _pitch).floor().clamp(1, 1000);
    final left = (size.width - columns * _pitch) / 2;
    final top = (size.height - rows * _pitch) / 2;
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < columns; x++) {
        final centre = Offset(left + (x + 0.5) * _pitch, top + (y + 0.5) * _pitch);
        _raise(canvas, RRect.fromRectAndRadius(Rect.fromCircle(center: centre, radius: 5), const Radius.circular(5)));
      }
    }
  }

  void _raise(Canvas canvas, RRect shape) {
    canvas.drawRRect(shape.shift(_relief), Paint()..color = ground.groove);
    canvas.drawRRect(shape, Paint()..color = ground.raised);
  }

  @override
  bool shouldRepaint(_PavingPainter old) => old.tread != tread || old.ground != ground || old.along != along;
}
