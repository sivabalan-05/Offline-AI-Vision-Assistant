import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assist/read/picture.dart';
import 'package:vision_assist/walk/watcher.dart';
import 'package:vision_assist/walk/way_finder.dart';

import 'served_models.dart';

/// Runs the whole of Walk on pictures of real walks and writes what it saw and said, for ml/walk/score_walk.py.
/// The pictures of one walk have names like "walk_000120.jpg", one for each second.
///
/// Run: python app/tool/serve_models.py      and in another window:
///      WALKS=/folder/with/pictures OUT=/new/file.csv flutter test tool/walk_check_test.dart
void main() {
  test('pictures of walks', timeout: const Timeout(Duration(minutes: 10)), () async {
    final files = Directory(Platform.environment['WALKS']!).listSync().whereType<File>().where((f) => f.path.endsWith('.jpg')).toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    final finder = OnDeviceWayFinder(ServedModels(), lens: 1935 / 2208); // the lens of the camera in these walks
    final rows = ['picture,metres,thing,unknown,touch,said'];
    var watcher = Watcher(), time = DateTime(2027), last = '';
    for (final file in files) {
      final name = file.uri.pathSegments.last.replaceAll('.jpg', '');
      final walk = name.substring(0, 32);
      if (walk != last) watcher = Watcher();
      last = walk;
      time = time.add(const Duration(seconds: 1));
      final sight = await finder.look(await Picture.open(file.readAsBytesSync()), near: Watcher.near);
      final alert = watcher.step(sight, time);
      rows.add([
        name, sight.metres?.toStringAsFixed(2) ?? '', sight.thing ?? '', sight.unknown, alert.touch.name, //
        [for (final line in alert.lines) line.text].join('. '),
      ].join(','));
    }
    File(Platform.environment['OUT']!).writeAsStringSync('${rows.join('\n')}\n');
  });
}
