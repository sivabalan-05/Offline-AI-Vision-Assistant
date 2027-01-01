import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assist/device/voice.dart';
import 'package:vision_assist/read/ocr/lines.dart';
import 'package:vision_assist/read/ocr/text_finder.dart';
import 'package:vision_assist/read/text/arrange.dart';
import 'package:vision_assist/read/text/roman.dart';
import 'package:vision_assist/read/text/sign_reader.dart';
import 'package:vision_assist/screens/reading_screen.dart';
import 'package:vision_assist/screens/text_screen.dart';
import 'package:vision_assist/speech.dart';
import 'package:vision_assist/words.dart';

import 'fakes.dart';
import 'medicine_test.dart' show NoModels;
import 'screens_test.dart' show show;
import 'voice_test.dart' show PretendDevice;

const kovil = '\u0B95\u0BCB\u0BB5\u0BBF\u0BB2\u0BCD', shop = '\u0B95\u0B9F\u0BC8'; // temple, shop

/// A text whose top left corner is at (x, y). [lean] turns the whole photo by so many degrees.
TextLine line(String text, double x, double y, double wide, double high, {double score = .99, int turn = 0, double lean = 0}) {
  final c = cos(lean * pi / 180), s = sin(lean * pi / 180);
  return TextLine(text, score, turn, [
    for (final (a, b) in [(x, y), (x + wide, y), (x + wide, y + high), (x, y + high)]) Dot(a * c - b * s, a * s + b * c),
  ]);
}

List<TextLine> sign({double lean = 0}) => [
      line('SH-163', 300, 0, 80, 20, lean: lean),
      line('ANIMALS', 320, 50, 200, 60, lean: lean),
      line('WILD', 200, 52, 100, 58, lean: lean),
      line('CROSSING', 210, 130, 250, 60, lean: lean),
    ];

void main() {
  // The same cases as in ml/tests/test_text_reading.py.
  final cases = <String, (List<TextLine>, List<String>, bool)>{
    'words become rows, the largest letters come first': (sign(), ['WILD ANIMALS', 'CROSSING', 'SH-163'], false),
    'a leaning sign': (sign(lean: 12), ['WILD ANIMALS', 'CROSSING', 'SH-163'], false),
    'two columns are not mixed': (
      [line('one', 0, 0, 100, 30), line('two', 0, 40, 100, 30), line('three', 200, 0, 100, 30), line('four', 200, 40, 100, 30)],
      ['one', 'two', 'three', 'four'],
      false
    ),
    'an unsure word is not said': ([line('PUSH', 0, 0, 100, 40), line('DOOR', 0, 60, 100, 40, score: .94)], ['PUSH'], true),
    'Tamil may be a little less sure': ([line(shop, 0, 0, 100, 40, score: .93)], [shop], false),
    'a single letter is left out, a single digit is not': ([line('4', 0, 0, 20, 40), line('B', 300, 0, 20, 40)], ['4'], false),
    'very small print is left out': ([line('EXIT', 0, 0, 200, 100), line('printed in Chennai', 0, 300, 100, 15)], ['EXIT'], false),
    'text the other way round is a mistake': (
      [line('NO HORN', 0, 0, 200, 40), line('ENTRY', 0, 50, 200, 40), line('OHON', 0, 99, 80, 40, turn: 2)],
      ['NO HORN', 'ENTRY'],
      false
    ),
    'nothing sure': ([line('GOT', 0, 0, 90, 90, score: .6)], [], true),
    'no text': ([], [], false),
  };
  for (final MapEntry(key: name, value: (lines, rows, missing)) in cases.entries) {
    test('on a sign: $name', () {
      final answer = arrange(lines);
      expect(answer.rows, rows);
      expect(answer.missing, missing);
    });
  }

  test('Tamil words in English letters', () {
    const words = {
      '\u0B95\u0BCB\u0BB5\u0BBF\u0BB2\u0BCD\u0BB5\u0BC6\u0BA3\u0BCD\u0BA3\u0BBF': 'Kovilvenni',
      '\u0B9A\u0BBF\u0BB5\u0B95\u0B99\u0BCD\u0B95\u0BC8': 'Sivagangai',
      '\u0BAA\u0BC7\u0BB0\u0BC1\u0BA8\u0BCD\u0BA4\u0BC1 \u0BA8\u0BBF\u0BB2\u0BC8\u0BAF\u0BAE\u0BCD': 'Perundhu nilaiyam', // bus stand
      '\u0B88\u0B9A\u0BCD\u0B9A\u0B99\u0BCD\u0B95\u0BC1\u0B9F\u0BBF': 'Eecchangudi',
      '\u0BAE\u0BB1\u0BCD\u0BB1\u0BC1\u0BAE\u0BCD': 'Matrum', // and
      '\u0B8E\u0BA9\u0BCD\u0BB1\u0BC1': 'Endru',
      '\u0BAA\u0B95\u0BC1\u0BA4\u0BBF - 44': 'Pagudhi - 44',
      'NH 209': 'NH 209',
    };
    words.forEach((tamil, roman) => expect(romanOf(tamil), roman));
  });

  group('a sign is said in its own language', () {
    final rows = [Line.written(kovil), Line.written('TEMPLE'), const Line(Words.someNotClear)];

    test('with a Tamil voice, also when the user has chosen English', () async {
      final device = PretendDevice(['en-IN', 'ta-IN']);
      final voice = DeviceVoice(sentences);
      await voice.use(Lang.english, .5);
      await voice.say(rows);
      expect(device.heard, ['ta-IN: $kovil', 'en-IN: TEMPLE', 'en-IN: ${Words.someNotClear}']);
    });

    test('without one, the English voice reads the Tamil words in English letters', () async {
      final device = PretendDevice(['en-IN']);
      final voice = DeviceVoice(sentences);
      await voice.use(Lang.tamil, .5);
      await voice.say(rows);
      expect(device.heard, ['en-IN: Kovil', 'en-IN: TEMPLE', 'ta/some_words_are_not_clear.mp3']);
    });
  });

  testWidgets('the card shows English letters only, and is dim when something is missing', (tester) async {
    final app = await fakeApp();
    bool bright() => tester.widget<ReadingScreen>(find.byType(ReadingScreen)).sure;
    await show(tester, app, TextScreen(answer: const SignText([kovil, 'TEMPLE']), again: (_) {}));
    expect(app.said.last, 'Kovil TEMPLE');
    expect(find.text('Kovil'), findsOneWidget);
    expect(bright(), true);
    await show(tester, app); // close it: each answer opens a new screen
    await show(tester, app, TextScreen(answer: const SignText(['1', '2', '3', '4', '5', '6'], missing: true), again: (_) {}));
    expect(app.said.last, '1 2 3 4 5 6 Some words are not clear', reason: 'all rows are said');
    expect(find.text('6'), findsNothing, reason: 'the card has room for five');
    expect(bright(), false);
  });

  testWidgets('the letters for reading are inside the app', (tester) async {
    await tester.runAsync(() async => expect(await OnDeviceSignReader(NoModels()).prepare(), true));
  });
}
