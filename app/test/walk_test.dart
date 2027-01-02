import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vision_assist/read/models.dart';
import 'package:vision_assist/read/picture.dart';
import 'package:vision_assist/speech.dart';
import 'package:vision_assist/walk/path.dart';
import 'package:vision_assist/walk/walk_screen.dart';
import 'package:vision_assist/walk/watcher.dart';
import 'package:vision_assist/walk/way_finder.dart';
import 'package:vision_assist/words.dart';

import 'fakes.dart';
import 'screens_test.dart' show show;

typedef Board = (double far, double left, double right, double bottom, double top);

/// The same artificial streets as in ml/tests/test_walk.py.
DepthMap street({double phone = 1.3, double lean = 10, double factor = 1, Board? box}) {
  final map = DepthMap(Float32List(112 * 63), 63, 112, 84);
  final s = sin(lean * pi / 180), c = cos(lean * pi / 180);
  for (var row = 0; row < map.height; row++) {
    for (var column = 0; column < map.width; column++) {
      final x = map.x(column), y = map.y(row);
      final down = y * c + s, ahead = c - y * s;
      var z = down > 0 ? phone / down : 0.0;
      if (z > 60) z = 0;
      if (box != null) {
        final (far, left, right, bottom, top) = box;
        final t = far / ahead, high = phone - t * down;
        if (x * t > left && x * t < right && high > bottom && high < top && (z == 0 || t < z)) z = t;
      }
      map.metres[row * map.width + column] = z * factor;
    }
  }
  return map;
}

class _Models implements Models {
  final asked = <String>[];
  @override
  Future<bool> load(List<String> names) async => true;
  @override
  Future<(List<double>, List<int>)> run(String name, Float32List input, List<int> shape) async {
    asked.add(name);
    expect(input.length, shape.reduce((a, b) => a * b));
    if (name == depthModel) return (List.filled(252 * 448, 1.0), [1, 448, 252]); // a wall, 1 metre away
    return ([.5, .5, .8, .8, for (var i = 0; i < 80; i++) i == 2 ? .9 : 0.0], [1, 1, 84]); // a car
  }
}

void main() {
  final cases = <String, (DepthMap, double?, bool)>{
    'a free street': (street(), null, true),
    'a pole': (street(box: (2, -.1, .1, 0, 3)), 2, true),
    'a pole beside the way': (street(box: (2, .6, .8, 0, 3)), null, true),
    'a low step is not seen': (street(box: (2, -1, 1, 0, .15)), null, true),
    'a branch at the head': (street(box: (2, -1, 1, 1.5, 1.9)), 2, true),
    'a roof above the head': (street(box: (2, -1, 1, 2.2, 3)), null, true),
    'a thing smaller than a hand': (street(box: (2, -.04, .04, 1, 1.1)), null, true),
    'the model says everything is a quarter too far': (street(factor: 1.25, box: (2, -.3, .3, 0, 1.7)), 2, true),
    'the phone leans a lot': (street(lean: 35, box: (1.5, -.3, .3, 0, 1)), 1.5, true),
    'a wall fills the picture': (street(lean: 0, box: (1, -5, 5, 0, 4)), 1, false),
    'looking down on a table is not the ground': (street(phone: .5, lean: 40), null, false),
    'nothing at all': (DepthMap(Float32List(112 * 63), 63, 112, 84), null, false),
  };
  for (final MapEntry(key: name, value: (map, metres, ground)) in cases.entries) {
    test(name, () {
      final way = lookAhead(map);
      expect(way.groundSeen, ground);
      expect(way.obstacle?.metres, metres == null ? isNull : closeTo(metres, .15));
      expect(way.unknown, metres == null && !ground);
    });
  }

  group('when to warn', () {
    late Watcher watcher;
    late DateTime now;
    setUp(() {
      watcher = Watcher();
      now = DateTime(2027);
    });
    Alert see({double? metres, String? thing, bool unknown = false, bool dark = false, int after = 1}) {
      now = now.add(Duration(seconds: after));
      return watcher.step(Sight(metres: metres, thing: thing, unknown: unknown, dark: dark), now);
    }

    String said(Alert alert) => [for (final line in alert.lines) line.text].join(', ');

    test('one picture only taps, the second one speaks', () {
      final first = see(metres: 2.2);
      expect((first.touch, said(first)), (Touch.near, ''));
      expect(said(see(metres: 2.1, thing: 'Person')), 'Person, 2 metres');
    });
    test('something very near is said at once', () {
      final alert = see(metres: .9, thing: 'Car');
      expect((alert.touch, said(alert)), (Touch.stop, 'Stop walking, Car'));
    });
    test('the same thing is not repeated, a nearer one is, and it is said again after some seconds', () {
      see(metres: 2.9);
      expect(said(see(metres: 2.8)), 'Something in the way, 3 metres');
      expect(said(see(metres: 2.9)), '');
      expect(said(see(metres: 1.9)), 'Something in the way, 2 metres');
      expect(said(see(metres: 2.0)), '');
      expect(said(see(metres: 2.0, after: 6)), 'Something in the way, 2 metres');
    });
    test('a new obstacle after a free piece is said again', () {
      see(metres: 2);
      see(metres: 2);
      see();
      see();
      see(metres: 2);
      expect(said(see(metres: 2)), 'Something in the way, 2 metres');
    });
    test('far things are left alone, and nothing ever says that the way is free', () {
      final alerts = [for (var i = 0; i < 20; i++) see(metres: i.isEven ? 4 : null)];
      expect(alerts.map(said), everyElement(''));
      expect(alerts.where((a) => a.touch == Touch.alive).length, inInclusiveRange(4, 6)); // but the phone taps: I am still looking
    });
    test('a covered camera is told after some seconds, and again', () {
      final all = [for (var i = 0; i < 9; i++) said(see(unknown: true))];
      expect(all.where((s) => s == '${Words.cannotSee}, ${Words.holdUpright}'), hasLength(2));
      expect(all.take(4), everyElement(''));
    });
    test('in the dark it says why', () {
      final all = [for (var i = 0; i < 5; i++) said(see(unknown: true, dark: true))];
      expect(all.last, '${Words.cannotSee}, ${Words.tooDark}');
    });
  });

  test('the thing at the place of the obstacle gives the name, and a doubtful one gives none', () {
    List<double> row(double x, double y, double w, double h, int thing, double score) =>
        [x, y, w, h, for (var i = 0; i < 80; i++) i == thing ? score : 0];
    final found = [...row(.5, .5, .4, .8, 0, .9), ...row(.9, .5, .1, .5, 2, .9), ...row(.5, .9, .2, .1, 16, .3), ...row(.2, .2, .1, .1, 27, .9)];
    expect(nameAt(.5, .6, found, 84), 'Person');
    expect(nameAt(.9, .6, found, 84), 'Car');
    expect(nameAt(.5, .92, found, 84), isNull); // a dog, but not sure
    expect(nameAt(.2, .2, found, 84), isNull); // a tie cannot stand in the way
  });

  test('only a near obstacle asks the second model for a name', () async {
    final models = _Models();
    final finder = OnDeviceWayFinder(models);
    Picture grey(int width, int height) => Picture(width, height)..bytes.fillRange(0, width * height * 3, 128);
    final sight = await finder.look(grey(360, 640), near: 3);
    expect(sight.metres, closeTo(1, .1));
    expect(sight.thing, 'Car');
    await finder.look(grey(640, 360), near: .5); // a picture that lies on its side is cut to the shape of a phone
    expect((await finder.look(Picture(360, 640), near: 3)).dark, true); // black: the models are not asked at all
    expect(models.asked, [depthModel, thingsModel, depthModel]);
  });

  test('every thing and every distance can be said in all languages', () {
    for (final text in {...names.values, for (var i = 0; i <= 3; i++) Words.metres(i)}) {
      expect(sentences.has(text), true, reason: text);
      for (final lang in Lang.values.where((l) => l != Lang.english)) {
        expect(sentences.text([Line(text)], lang), isNot(text));
      }
    }
  });

  testWidgets('without its models Walk says so', (tester) async {
    final app = await fakeApp(way: FakeWay(inside: false));
    await show(tester, app);
    await tester.tap(find.bySemanticsLabel('Walk'));
    await tester.pumpAndSettle();
    expect(app.said, containsAllInOrder([Words.walkStart, '${Words.noWalkModel} ${Words.noModelHelp}']));
  });

  testWidgets('the card shows the thing and the distance, and never that the way is free', (tester) async {
    final app = await fakeApp();
    Widget view(Sight sight) => Scaffold(
        body: WalkView(key: UniqueKey(), sight: sight, picture: const ColoredBox(color: Colors.grey), lightOn: false, onStop: () {}, onLight: () {}));
    await show(tester, app, view(const Sight(metres: 2.1, thing: 'Person')));
    expect(find.text('Person'), findsOneWidget);
    expect(find.text('2 metres'), findsOneWidget);
    await show(tester, app, view(const Sight(metres: .8)));
    expect(find.text(Words.stopWalking), findsOneWidget);
    await show(tester, app, view(const Sight()));
    expect(find.text(Words.lookingAhead), findsOneWidget);
    await show(tester, app, view(const Sight(unknown: true)));
    expect(find.text(Words.cannotSee), findsOneWidget);
  });
}
