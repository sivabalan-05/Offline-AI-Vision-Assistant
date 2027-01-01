import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assist/read/bus/bus_reader.dart';
import 'package:vision_assist/read/medicine/expiry.dart';
import 'package:vision_assist/read/medicine/medicine_match.dart';
import 'package:vision_assist/read/medicine/medicine_reader.dart';
import 'package:vision_assist/read/models.dart';
import 'package:vision_assist/read/ocr/lines.dart';
import 'package:vision_assist/read/ocr/text_finder.dart';
import 'package:vision_assist/read/picture.dart';
import 'package:vision_assist/screens/medicine_screen.dart';
import 'package:vision_assist/screens/reading_screen.dart';
import 'package:vision_assist/speech.dart';

import 'fakes.dart';
import 'screens_test.dart' show show;

class NoModels implements Models {
  @override
  Future<bool> load(List<String> names) async => true;
  @override
  Future<(List<double>, List<int>)> run(String name, Float32List input, List<int> shape) => throw UnimplementedError();
}

/// The rows of a CSV file. Cells in quotes may hold commas and, doubled, quotes.
List<List<String>> csv(String file) => [
      for (final line in File(file).readAsLinesSync())
        [
          for (final m in RegExp('(?:^|,)(?:"((?:[^"]|"")*)"|([^,]*))').allMatches(line))
            (m[1] ?? m[2]!).replaceAll('""', '"'),
        ],
    ];

void main() {
  Expiry? read(List<String> texts, [double score = .95]) => findExpiry([for (final t in texts) (t, score)]);

  test('the expiry date is only said when it is clear', () {
    expect(read(['MFG.JUL.2024', 'EXP.JUN.2027']), const Expiry(2027, 6));
    expect(read(['MFG.DT.NOV 2020 EXP.DT.APR2021']), const Expiry(2021, 4), reason: 'both in one line');
    expect(read(['EXP. 12/26']), const Expiry(2026, 12));
    expect(read(['EXP 30/06/2027']), const Expiry(2027, 6));
    expect(read(['EXP 05/06/2027']), const Expiry(2027, 6), reason: 'in India the day comes first');
    expect(read(['EXP 05-12-27']), const Expiry(2027, 12));
    expect(read(['EXP 06/30/2027']), const Expiry(2027, 6), reason: 'the American way');
    expect(read(['MEG.', '08/2026', 'EXP.', '08/2029']), const Expiry(2029, 8), reason: 'the later of two dates');
    expect(read(['MFG, AUG 2026', 'EXD, AUG 2020']), null, reason: 'the later date is when it was made');
    expect(read(['08.2027', '05.2027']), null, reason: 'two strips in one photo');
    expect(read(['EXP 05/2026', '05/2028']), null, reason: 'a later date stands somewhere else');
    expect(read(['EXP 05/2026', 'EXP 06/2026']), null, reason: 'two expiry dates');
    expect(read(['JUN.2027']), null, reason: 'one date alone can be either');
    expect(read(['EXP.JUN.2027'], .89), null, reason: 'the OCR is not sure');
    expect(read(['B.No. 4407', 'M.L. 25/12']), null);
    expect(read([]), null);
  });

  test('a medicine is good until the last day of its month', () {
    expect(const Expiry(2027, 1).isOver(DateTime(2027, 1, 31, 23)), false);
    expect(const Expiry(2027, 1).isOver(DateTime(2027, 2)), true);
    expect(const Expiry(2026, 12).isOver(DateTime(2027, 1)), true);
  });

  test('the names on 208 photos are the same as in Python', () {
    final matcher = MedicineMatcher(File('assets/medicine/ingredients.txt').readAsStringSync(), File('assets/medicine/brands.txt').readAsStringSync());
    final [head, ...rows] = csv('../results/medicine_match.csv');
    expect(rows.length, 208);
    for (final cells in rows) {
      final row = Map.fromIterables(head, cells);
      final found = matcher.find(row['ocr_text']!.split(' / '));
      expect('${found ?? '||'}', '${row['brand']}|${row['ingredients']}|${row['sure']}', reason: row['photo']);
    }
    expect(matcher.find(['RABLET']), null, reason: 'rather a misread "tablet"');
  });

  test('a quarter to the left', () {
    final picture = Picture(3, 2, Uint8List.fromList([for (var i = 0; i < 6; i++) ...[i, i, i]])); // 0 1 2 / 3 4 5
    final turned = picture.quarterLeft();
    expect((turned.width, turned.height), (2, 3));
    expect([for (var i = 0; i < 18; i += 3) turned.bytes[i]], [2, 5, 1, 4, 0, 3]);
    expect(picture.within(3), same(picture));
  });

  test('lines are sorted as a person reads them', () {
    TextLine line(String text, int turn, double down, double along) => TextLine(text, 1, turn, [Dot(along, down)]);
    final lines = inReadingOrder([line('d', 2, 0, 0), line('b', 0, 12, 90), line('c', 0, 60, 5), line('a', 0, 15, 10)]);
    expect([for (final l in lines) l.text].join(), 'abcd');
  });

  // The lists must be named in pubspec.yaml too: a test that reads them from the disk does not see when they are missing.
  testWidgets('all lists for bus and medicine are inside the app', (tester) async {
    await tester.runAsync(() async {
      expect(await OnDeviceBusReader(NoModels()).prepare(), true);
      expect(await OnDeviceMedicineReader(NoModels()).prepare(), true);
    });
  });

  testWidgets('the answer names the medicine, its date, and always asks to be sure', (tester) async {
    const sure = Medicine('Eldoper', ['Loperamide'], sure: true), vitamins = ['A', 'B', 'C', 'D'];
    final today = DateTime(2027, 1, 1);
    String said(Medicine? medicine, Expiry? expiry) => [
          for (final line in MedicineScreen(answer: MedicineAnswer(medicine, expiry), today: today, again: (_) {}).lines) line.text,
        ].join(' | ');
    expect(said(sure, const Expiry(2027, 1)), 'Eldoper, Loperamide | Expires in January 2027 | Ask someone to be sure');
    expect(said(sure, const Expiry(2026, 12)), 'Eldoper, Loperamide | Expired in December 2026. Do not take it. | Ask someone to be sure');
    expect(said(const Medicine('', ['Paracetamol'], sure: false), null), 'Maybe Paracetamol | Expiry date not clear | Ask someone to be sure');
    expect(said(const Medicine('Neurobion', vitamins, sure: true), null), startsWith('Neurobion | '));
    expect(said(null, const Expiry(2028, 1)), startsWith('Name not clear | Expires in January 2028'));

    final app = await fakeApp();
    bool bright() => tester.widget<ReadingScreen>(find.byType(ReadingScreen)).sure;
    await show(tester, app, MedicineScreen(answer: const MedicineAnswer(sure, Expiry(2029, 10)), today: today, again: (_) {}));
    expect(app.said.last, 'Eldoper, Loperamide Expires in October 2029 Ask someone to be sure');
    expect(bright(), true);
    await show(tester, app, MedicineScreen(answer: const MedicineAnswer(sure, Expiry(2026, 1)), today: today, again: (_) {}));
    expect(bright(), false, reason: 'expired');
  });

  test('the month is said in the language of the voice', () {
    const line = Line('Expires in {x}', 'June 2027');
    expect(sentences.text([line], Lang.english), 'Expires in June 2027');
    expect(sentences.text([line], Lang.hindi), startsWith('${sentences.text([const Line('June')], Lang.hindi)} 2027'));
    expect(sentences.pieces([line]), ['June', '2027', 'Expires in {x}']);
  });
}
