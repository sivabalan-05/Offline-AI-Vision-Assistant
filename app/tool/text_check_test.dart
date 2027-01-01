import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assist/read/text/sign_reader.dart';

import '../test/medicine_test.dart' show csv;
import 'served_models.dart';

/// Does the app read the 52 signs like our Python code? Compares with results/text_reading.csv and writes
/// results/text_reading_app.csv. How to run it: see tool/serve_models.py.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null; // tests may not use the network, but the models answer on this computer

  test('the app reads signs like the Python code', () async {
    final reader = OnDeviceSignReader(ServedModels());
    expect(await reader.prepare(), true);
    final [head, ...all] = csv('../results/text_reading.csv');
    final photos = [for (final cells in all) Map.fromIterables(head, cells)];
    const folders = {
      'new signs': '../data/public/images/signs',
      'test signs': '../data/test_set/images/text',
      'drawn signs': '../data/test_generated/images/text',
    };
    final lines = List.filled(photos.length, '');
    var next = 0, same = 0, rows = 0, sameRows = 0;

    Future<void> work() async {
      while (next < photos.length) {
        final i = next++, photo = photos[i];
        final said = (await reader.read(File('${folders[photo['set']]}/${photo['photo']}')))?.rows ?? [];
        final python = photo['said']!;
        if (said.join(' | ') == python) same++;
        final expected = python.split(' | ').where((row) => row.isNotEmpty);
        rows += expected.length;
        sameRows += expected.where(said.contains).length;
        lines[i] = [photo['set'], photo['photo'], '"${said.join(' | ').replaceAll('"', '""')}"'].join(',');
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) work()]); // four photos at a time
    File('../results/text_reading_app.csv').writeAsStringSync('set,photo,said\n${lines.join('\n')}\n');
    // ignore: avoid_print
    print('everything the same on $same of ${photos.length} signs; $sameRows of $rows rows the same');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
