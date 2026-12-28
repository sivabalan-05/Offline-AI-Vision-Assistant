import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assist/modes.dart';
import 'package:vision_assist/read/note_model.dart';
import 'package:vision_assist/speech.dart';
import 'package:vision_assist/words.dart';

import 'fakes.dart';

const others = [Lang.tamil, Lang.malayalam, Lang.hindi];

/// The letters of each language. The screen may only use the plain English ones.
final letters = {
  Lang.tamil: RegExp(r'[\u0B80-\u0BFF]'),
  Lang.malayalam: RegExp(r'[\u0D00-\u0D7F]'),
  Lang.hindi: RegExp(r'[\u0900-\u097F]'),
};

/// Every fixed text in lib/words.dart, read from the file itself so that none can be forgotten.
Iterable<String> textsOfTheApp() sync* {
  for (final line in File('lib/words.dart').readAsLinesSync()) {
    // Lines with a $ put a text together. Those are tested below.
    if (line.trim().startsWith('//') || line.startsWith('import') || line.contains(r'$')) continue;
    for (final text in RegExp(r"'([^']+)'").allMatches(line)) {
      yield text[1]!;
    }
  }
  for (final value in noteValues.nonNulls) {
    yield Words.rupees(value);
  }
}

void main() {
  test('every text of the app is said in Tamil, Malayalam and Hindi', () {
    expect(textsOfTheApp().length, greaterThan(70));
    for (final text in textsOfTheApp()) {
      expect(sentences.has(text), isTrue, reason: text);
      for (final lang in others) {
        expect(sentences.text([Line(text)], lang), matches(letters[lang]!), reason: '$text in ${lang.label}');
      }
    }
  });

  test('every text and every time has a recording in Tamil and Malayalam', () {
    final times = [for (var m = 0; m < 24 * 60; m++) Line(Words.clock(m))];
    final pieces = sentences.pieces([for (final text in textsOfTheApp()) Line(text), ...times]).toSet();
    for (final piece in pieces.where((p) => int.tryParse(p) == null)) {
      for (final lang in others.where((l) => l.clips)) {
        expect(File('assets/speech/${lang.code}/${clipName(piece)}').existsSync(), isTrue, reason: '$piece ${lang.code}');
      }
    }
  });

  test('the screen has only English letters', () {
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      for (final lang in others) {
        expect(file.readAsStringSync(), isNot(matches(letters[lang]!)), reason: file.path);
      }
    }
  });

  test('a time is said in words', () {
    expect(sentences.pieces([Line(Words.clock(20 * 60))]), ['Night', "8 o'clock"]);
    expect(sentences.pieces([Line(Words.clock(8 * 60 + 5))]), ['Morning', "8 o'clock and", '5 minutes']);
    expect(sentences.pieces([Line(Words.clock(13 * 60 + 7))]), ['Noon', "1 o'clock and", '7', 'minutes']);
    expect(sentences.pieces([Line(Words.clock(0))]), ['Night', "12 o'clock"]);
    expect(sentences.text([Line(Words.clock(1200))], Lang.english), '8:00 pm');
  });

  test('names stay as they are, and known words are translated', () {
    const ask = [Line(Words.removeQuestion, 'Dolo 650')];
    expect(sentences.text(ask, Lang.english), 'Remove Dolo 650?');
    expect(sentences.pieces(ask), ['Dolo 650', Words.removeQuestion]); // the name comes first
    for (final lang in others) {
      expect(sentences.text(ask, lang), allOf(startsWith('Dolo 650 '), isNot(contains('{x}'))));
      final bus = sentences.text([Line(Words.notReadyHelp, Words.mode(Mode.bus))], lang);
      expect(bus, startsWith(sentences.text([Line(Words.mode(Mode.bus))], lang)));
    }
  });

  test('the Tamil voice gets the Tamil name of a place, the screen and the other voices the English one', () {
    final line = Line(Words.onTheBoard, vellore.english, vellore.tamil);
    expect(line.text, 'On the board: Vellore');
    expect(sentences.text([line], Lang.tamil), startsWith(vellore.tamil));
    expect(sentences.text([line], Lang.hindi), startsWith('Vellore'));
  });

  test('there is a pause between two sentences', () {
    expect(sentences.text(const [Line(Words.notSure), Line(Words.notSureHelp)], Lang.english),
        'Not sure. Open out one note, hold it in good light and try again.');
  });
}
