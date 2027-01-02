import 'package:flutter/foundation.dart';

import '../look/aimer.dart';
import '../read/models.dart';
import '../read/picture.dart';
import 'path.dart';

/// What the camera sees on the way at one moment.
class Sight {
  const Sight({this.metres, this.thing, this.unknown = false, this.dark = false});

  /// How far away the nearest obstacle is, or null when none was seen. That does not mean that the way is free.
  final double? metres;

  /// Its name from [names], or null when it is something else.
  final String? thing;

  /// Neither the ground nor an obstacle can be seen.
  final bool unknown;

  /// There is too little light to see anything.
  final bool dark;
}

/// Looks for obstacles in front of a walking person, on the device itself.
abstract class WayFinder {
  /// Loads the models. Returns false if one is not inside the app.
  Future<bool> prepare();

  /// [picture] is upright. [near]: only an obstacle nearer than this gets a name, because that takes extra time.
  Future<Sight> look(Picture picture, {required double near});
}

const depthModel = 'walk_depth', thingsModel = 'walk_things';
const _wide = 252, _high = 448; // the size that the depth model was made for
const _side = 640; // the other model sees a square
const _sure = .4; // lowest score for a name

/// The things that the detector knows and that can stand in the way, with their number in its list.
const names = <int, String>{
  0: 'Person', 1: 'Bicycle', 2: 'Car', 3: 'Two-wheeler', 5: 'Bus', 7: 'Truck', 13: 'Bench', 15: 'Cat', 16: 'Dog', //
  18: 'Goat', 19: 'Cow', 24: 'Bag', 28: 'Bag', 56: 'Chair', 57: 'Sofa', 58: 'Plant', 59: 'Bed', 60: 'Table', 72: 'Fridge',
};

class OnDeviceWayFinder implements WayFinder {
  OnDeviceWayFinder(this._models, {this.lens = .75});

  final Models _models;

  /// The focal length compared with the long side of the picture. The phone does not tell it; .75 is usual for a main camera.
  final double lens;

  @override
  Future<bool> prepare() => _models.load([depthModel, thingsModel]);

  @override
  Future<Sight> look(Picture picture, {required double near}) async {
    if (_light(picture) < Aimer.darkest) return const Sight(unknown: true, dark: true);
    final upright = portrait(picture);
    final (metres, _) = await _models.run(depthModel, await compute(_forDepth, upright), [1, 3, _high, _wide]);
    final way = await compute(lookAhead,
        DepthMap(Float32List.fromList(metres), _wide, _high, lens * _longSide(picture, upright) * _high));
    final obstacle = way.obstacle;
    if (obstacle == null || obstacle.metres > near) return Sight(metres: obstacle?.metres, unknown: way.unknown);
    final (found, shape) = await _models.run(thingsModel, await compute(_forThings, upright), [1, 3, _side, _side]);
    return Sight(metres: obstacle.metres, thing: nameAt(obstacle.x, obstacle.y, found, shape.last));
  }

  /// How bright the picture is, from 0 to 1. Every 50th value is enough for that.
  static double _light(Picture picture) {
    var sum = 0, count = 0;
    for (var i = 0; i < picture.bytes.length; i += 50) {
      sum += picture.bytes[i];
      count++;
    }
    return sum / count / 255;
  }

  /// How long the long side of the whole picture is, when the height of the part we use is 1.
  static double _longSide(Picture whole, Picture part) =>
      (whole.width > whole.height ? whole.width : whole.height) / part.height;
}

/// The middle of the picture in the shape of an upright phone (9 to 16). A phone's own picture has it already.
Picture portrait(Picture picture) {
  final wide = (picture.height * _wide / _high).round();
  if (wide >= picture.width) return picture;
  final left = (picture.width - wide) ~/ 2;
  return picture.crop(left, 0, left + wide, picture.height);
}

/// The colours as the depth model learned them: with the average of all its training photos taken away.
Float32List _forDepth(Picture picture) =>
    _values(picture.resize(_wide, _high, cubic: true), const [.485, .456, .406], const [.229, .224, .225]);

Float32List _forThings(Picture picture) => _values(picture.resize(_side, _side), const [0, 0, 0], const [1, 1, 1]);

/// All red values first, then green, then blue.
Float32List _values(Picture small, List<double> average, List<double> spread) {
  final count = small.width * small.height;
  final values = Float32List(3 * count);
  for (var i = 0; i < count; i++) {
    for (var c = 0; c < 3; c++) {
      values[c * count + i] = (small.bytes[i * 3 + c] / 255 - average[c]) / spread[c];
    }
  }
  return values;
}

/// The name of the thing at this place, or null. Each row of [found] has the middle and the size of a box, then one score for each
/// thing that the detector knows.
String? nameAt(double x, double y, List<double> found, int columns) {
  String? best;
  var most = _sure;
  for (var row = 0; row + columns <= found.length; row += columns) {
    if ((x - found[row]).abs() > found[row + 2] / 2 || (y - found[row + 1]).abs() > found[row + 3] / 2) continue;
    for (final MapEntry(key: number, value: name) in names.entries) {
      final score = found[row + 4 + number];
      if (score > most) (best, most) = (name, score);
    }
  }
  return best;
}
