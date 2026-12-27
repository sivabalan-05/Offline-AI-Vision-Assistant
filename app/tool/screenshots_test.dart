import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vision_assist/design/palette.dart';
import 'package:vision_assist/look/aim_view.dart';
import 'package:vision_assist/look/aimer.dart';
import 'package:vision_assist/screens/add_tablet_screen.dart';
import 'package:vision_assist/screens/answer_screen.dart';
import 'package:vision_assist/screens/home_screen.dart';
import 'package:vision_assist/screens/message_screen.dart';
import 'package:vision_assist/screens/settings_screen.dart';
import 'package:vision_assist/screens/tablets_screen.dart';
import 'package:vision_assist/screens/voice_screen.dart';
import 'package:vision_assist/speech.dart';
import 'package:vision_assist/words.dart';

import '../test/fakes.dart';
import '../test/screens_test.dart' show show;

/// Draws every screen into tool/shots/, for the report and to check the design.
/// Run: flutter test --update-goldens tool/screenshots_test.dart
void main() {
  setUpAll(() async {
    await (FontLoader('Anek')..addFont(rootBundle.load('assets/fonts/AnekTamil.ttf'))).load();
  });

  void shot(String name, Widget screen, {bool dark = false}) {
    testWidgets(name, (tester) async {
      final app = await fakeApp(lang: Lang.tamil, dark: dark, tablets: true);
      await show(tester, app, screen);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
    });
  }

  Widget aim(Aim aim) => Scaffold(
        body: AimView(
            aim: aim, preview: const ColoredBox(color: Color(0xFF55524C)), lightOn: false,
            onTakeNow: () {}, onStop: () {}, onLight: () {}),
      );

  void again(BuildContext _) {}

  shot('voice', const VoiceScreen());
  shot('home', const HomeScreen());
  shot('home_dark', const HomeScreen(), dark: true);
  shot('aim_left', aim(Aim.left));
  shot('aim_still', aim(Aim.holdStill));
  shot('aim_dark', aim(Aim.tooDark));
  for (final value in [10, 20, 50, 100, 200, 500, 2000]) {
    shot('note_$value', AnswerScreen(value: value, again: again));
  }
  shot('not_sure', MessageScreen(title: Words.notSure, help: const Line(Words.notSureHelp), again: again));
  shot('tablets', const TabletsScreen());
  shot('add_tablet', const AddTabletScreen());
  shot('settings', const SettingsScreen());

  test('text is easy to read on every ground', () {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance() + .05, b.computeLuminance() + .05);
      return x > y ? x / y : y / x;
    }

    expect(contrast(turmeric, brinjal), greaterThan(7));
  });
}
