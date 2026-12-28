import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assist/read/bus/bus_reader.dart';
import 'package:vision_assist/read/bus/place_match.dart';
import 'package:vision_assist/read/models.dart';

/// The real models, run by tool/serve_models.py on this computer.
class ServedModels implements Models {
  final _client = HttpClient();

  @override
  Future<bool> load(List<String> names) async => true;

  @override
  Future<(List<double>, List<int>)> run(String name, Float32List input, List<int> shape) async {
    final request = await _client.post('127.0.0.1', 8787, name);
    request.headers.set('shape', jsonEncode(shape));
    request.contentLength = input.lengthInBytes;
    request.add(input.buffer.asUint8List(input.offsetInBytes, input.lengthInBytes));
    final answer = await request.close();
    final bytes = BytesBuilder();
    await answer.forEach(bytes.add);
    final numbers = Float32List.sublistView(Uint8List.fromList(bytes.takeBytes())); // the buffer itself can be longer
    return (numbers, (jsonDecode(answer.headers.value('shape')!) as List).cast<int>());
  }
}

/// Does the app read the 33 test photos like our Python code? Compares with results/bus_reading_found.csv and
/// writes results/bus_reading_app.csv. How to run it: see tool/serve_models.py.
void main() {
  test('the app reads buses like the Python code', () async {
    final lists = BusLists(jsonDecode(File('assets/bus/bus.json').readAsStringSync()) as Map<String, dynamic>);
    final reader = OnDeviceBusReader(ServedModels(), lists);
    final out = StringBuffer('photo,number_app,number_python,places_app,places_python\n');
    var sameNumber = 0, samePlaces = 0, all = 0;
    for (final row in File('../results/bus_reading_found.csv').readAsLinesSync().where((l) => l.startsWith('bus_boards/'))) {
      final cells = row.split(',');
      final answer = await reader.read(File('../data/public/images/${cells[0]}'));
      final number = answer?.number ?? '', places = ([for (final p in answer?.places ?? const <Place>[]) p.english]..sort()).join('; ');
      out.writeln([cells[0], number, cells[2], places, cells[5]].join(','));
      all++;
      if (number == cells[2]) sameNumber++;
      if (places == cells[5]) samePlaces++;
    }
    File('../results/bus_reading_app.csv').writeAsStringSync('$out');
    // ignore: avoid_print
    print('same number $sameNumber of $all, same places $samePlaces of $all');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
