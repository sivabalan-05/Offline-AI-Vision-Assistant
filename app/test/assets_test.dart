import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Flutter packs only the folders that pubspec.yaml names. A forgotten one is not noticed before the app runs on a phone.
void main() {
  test('every folder in assets/ is packed into the app', () {
    final pubspec = File('pubspec.yaml').readAsLinesSync().map((line) => line.trim()).toSet();
    final folders = {
      for (final file in Directory('assets').listSync(recursive: true).whereType<File>())
        if (!file.uri.pathSegments.last.startsWith('.')) file.parent.path.replaceAll(r'\', '/'),
    }..remove('assets'); // single files there are named one by one
    expect(folders, contains('assets/scene'));
    for (final folder in folders) {
      expect(pubspec, contains('- $folder/'));
    }
  });
}
