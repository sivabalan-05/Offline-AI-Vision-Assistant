import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assist/look/aimer.dart';
import 'package:vision_assist/look/frame_meter.dart';
import 'package:vision_assist/read/scene/things.dart';
import 'package:vision_assist/screens/scene_screen.dart';
import 'package:vision_assist/speech.dart';
import 'package:vision_assist/words.dart';

import 'fakes.dart';
import 'screens_test.dart' show show;

void main() {
  // Real sentences of our model, or close to them.
  const cases = <String, List<String>>{
    'a man is riding a bicycle on the street, and a black cow is walking beside him.': ['People', 'Bicycle', 'Road', 'Cow'],
    // The car was on the right: a direction is never passed on.
    'A white car is parked on the left side of the image, and a tree is on the right side.': ['Car', 'Tree'],
    'a street with a building with a sign that says SAI PONDIGHERY BRAND.': ['Road', 'Building', 'Signboard'],
    'A book with a picture of a dog and a dog on it.': ['Book'],
    "a close up of a cow's hide": [],
    'A menu that is not clearly visible.': [],
    'a can of tuna on a white table': ['Tin', 'Table'],
    'a door that can be seen': ['Door'],
    'two cars and a car': ['Car'],
    'a purple thing': [],
    '': [],
  };
  for (final MapEntry(key: sentence, value: found) in cases.entries) {
    test('things in "$sentence"', () => expect(thingsIn(sentence), found));
  }

  test('no more things than one can remember', () {
    expect(thingsIn('a car, a bus, a dog, a cat, a tree, a door, a wall and a bed'), hasLength(mostThings));
  });

  test('each word belongs to one thing, and each thing can be said in every language', () {
    final words = [for (final value in things.values) ...value.split(' ')];
    expect(words.toSet().length, words.length);
    for (final thing in things.keys) {
      expect(sentences.has(thing), true, reason: thing);
      for (final lang in Lang.values.where((l) => l != Lang.english)) {
        expect(sentences.text([Line(thing)], lang), isNot(thing));
      }
    }
  });

  testWidgets('the answer is always a guess: dim glass, a careful touch and a warning', (tester) async {
    final app = await fakeApp();
    await show(tester, app, SceneScreen(found: const ['Cow', 'Road'], again: (_) {}));
    expect(app.said, ['There may be Cow Road ${Words.onlyGuess}']);
    expect(app.felt.soft, greaterThan(0));
    expect(app.felt.firm, 0);
    expect(find.text('Cow'), findsOneWidget);
    expect(find.text(Words.onlyGuess), findsOneWidget);
  });

  test('around the user there is no left or right to find, only a still hand', () {
    final aimer = Aimer.forScene();
    final aims = [for (var i = 0; i < 6; i++) aimer.step(const FrameReading(light: .5, detail: .1, x: .9, y: -.9))];
    expect(aims, isNot(anyOf(contains(Aim.left), contains(Aim.right), contains(Aim.up), contains(Aim.down))));
    expect(aims.last, Aim.ready);
  });
}
