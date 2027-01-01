import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assist/read/medicine/medicine_reader.dart';

import '../test/medicine_test.dart' show csv;
import 'served_models.dart';

/// Does the app read the 48 real strips like our Python code? Compares with results/medicine_reading.csv and writes
/// results/medicine_reading_app.csv. How to run it: see tool/serve_models.py.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null; // tests may not use the network, but the models answer on this computer

  test('the app reads strips like the Python code', () async {
    final reader = OnDeviceMedicineReader(ServedModels());
    expect(await reader.prepare(), true);
    final [head, ...all] = csv('../results/medicine_reading.csv');
    final rows = [for (final cells in all) Map.fromIterables(head, cells)].where((row) => row['set'] != 'drawn').toList();
    final folders = {'strips': '../data/test_set/images/medicine', 'new strips': '../data/public/images/medicine'};
    final lines = List.filled(rows.length, '');
    var next = 0, sameName = 0, sameDate = 0;

    Future<void> work() async {
      while (next < rows.length) {
        final i = next++, row = rows[i];
        final answer = await reader.read(File('${folders[row['set']]}/${row['photo']}'));
        final name = '${answer?.medicine ?? '||'}', date = '${answer?.expiry ?? ''}';
        final python = '${row['brand']}|${row['ingredients']}|${row['sure']}';
        if (name == python) sameName++;
        if (date == row['expiry']) sameDate++;
        lines[i] = [row['set'], '"${row['photo']}"', name, python, date, row['expiry']].join(',');
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) work()]); // four photos at a time
    File('../results/medicine_reading_app.csv')
        .writeAsStringSync('set,photo,name_app,name_python,expiry_app,expiry_python\n${lines.join('\n')}\n');
    // ignore: avoid_print
    print('same name $sameName of ${rows.length}, same date $sameDate of ${rows.length}');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
