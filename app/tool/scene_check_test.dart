import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assist/read/scene/scene_reader.dart';
import 'package:vision_assist/read/scene/things.dart';

/// What does "Around me" say about real photos? Runs the app's own code with the real model on this computer and writes
/// results/scene_app.csv. Needs the two model files in assets/scene/.
/// Run: flutter test tool/scene_check_test.dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the things named on the scene photos', () async {
    final reader = OnDeviceSceneReader((name) async => 'assets/scene/$name');
    expect(await reader.prepare(), true);
    final lines = <String>[], times = <int>[];
    for (final folder in ['data/test_set/images/scene', 'data/public/images/scenes_check']) {
      final photos = [...Directory('../$folder').listSync().whereType<File>().where((f) => f.path.endsWith('.jpg'))];
      for (final photo in photos..sort((a, b) => a.path.compareTo(b.path))) {
        final clock = Stopwatch()..start();
        final sentence = await reader.describe(photo);
        times.add(clock.elapsedMilliseconds);
        lines.add('${folder.split('/')[1]},${photo.uri.pathSegments.last},${thingsIn(sentence).join(' | ')},"${sentence.replaceAll('"', '""')}"');
      }
    }
    File('../results/scene_app.csv').writeAsStringSync('set,photo,said,sentence_of_the_model\n${lines.join('\n')}\n');
    times.sort();
    // ignore: avoid_print
    print('${lines.length} photos, middle time ${times[times.length ~/ 2]} ms on this computer');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
