import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../speech.dart';
import '../words.dart';
import 'reading_screen.dart';

/// The things in front of the camera. The glass is always dim: the model guesses, it can miss a person or a car, and it never knows
/// whether the way is free.
class SceneScreen extends StatelessWidget {
  const SceneScreen({super.key, required this.found, this.photo, required this.again});

  final List<String> found; // names from read/scene/things.dart
  final Uint8List? photo;
  final void Function(BuildContext context) again;

  @override
  Widget build(BuildContext context) => ReadingScreen(
        lines: [const Line(Words.thereMayBe), for (final thing in found) Line(thing), const Line(Words.onlyGuess)],
        sure: false,
        words: [
          for (final (i, thing) in found.indexed) (thing, i == 0 ? 42 : 34),
          (Words.onlyGuess, 24),
        ],
        photo: photo,
        again: again,
      );
}
