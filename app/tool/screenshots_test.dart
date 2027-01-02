import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vision_assist/design/glass.dart';
import 'package:vision_assist/design/palette.dart';
import 'package:vision_assist/design/sea.dart';
import 'package:vision_assist/look/aim_view.dart';
import 'package:vision_assist/look/aimer.dart';
import 'package:vision_assist/screens/add_tablet_screen.dart';
import 'package:vision_assist/read/bus/bus_reader.dart';
import 'package:vision_assist/read/bus/place_match.dart';
import 'package:vision_assist/screens/answer_screen.dart';
import 'package:vision_assist/read/medicine/expiry.dart';
import 'package:vision_assist/read/medicine/medicine_match.dart';
import 'package:vision_assist/read/medicine/medicine_reader.dart';
import 'package:vision_assist/read/text/arrange.dart';
import 'package:vision_assist/screens/bus_screen.dart';
import 'package:vision_assist/screens/medicine_screen.dart';
import 'package:vision_assist/screens/home_screen.dart';
import 'package:vision_assist/screens/message_screen.dart';
import 'package:vision_assist/screens/scene_screen.dart';
import 'package:vision_assist/screens/settings_screen.dart';
import 'package:vision_assist/screens/tablets_screen.dart';
import 'package:vision_assist/screens/voice_screen.dart';
import 'package:vision_assist/screens/text_screen.dart';
import 'package:vision_assist/speech.dart';
import 'package:vision_assist/walk/walk_screen.dart';
import 'package:vision_assist/walk/way_finder.dart';
import 'package:vision_assist/words.dart';

import '../test/fakes.dart';
import '../test/screens_test.dart' show show;

/// The letters of an Android phone, which come with Flutter. Without them a test draws only boxes.
Future<void> loadRoboto() async {
  final folder = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    loader.addFont(File('$folder/Roboto-$weight.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
  }
  await loader.load();
}

/// Draws every screen into tool/shots/, for the report and to check the design.
/// Run: flutter test --update-goldens tool/screenshots_test.dart
void main() {
  setUpAll(() async {
    await loadRoboto();
    await Sea.load();
    expect(Sea.program, isNotNull); // the real glass, not the plain panels
  });

  void shot(String name, Widget screen, {bool dark = false, Size? window}) {
    testWidgets(name, (tester) async {
      final app = await fakeApp(lang: Lang.tamil, dark: dark, tablets: true);
      await show(tester, app, screen);
      if (window != null) {
        tester.view.physicalSize = window * 3;
        await tester.pump(const Duration(seconds: 1));
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
    });
  }

  Widget aim(Aim aim) => Scaffold(
        body: AimView(
            aim: aim, preview: const ColoredBox(color: Color(0xFF55524C)), lightOn: false,
            onTakeNow: () {}, onStop: () {}, onLight: () {}),
      );

  void again(BuildContext _) {}
  final chennai = Place('Chennai', '', .8, const []);

  shot('voice', const VoiceScreen());
  Widget walk(Sight sight) => Scaffold(
        body: WalkView(
            sight: sight, picture: const ColoredBox(color: Color(0xFF55524C)), lightOn: false, onStop: () {}, onLight: () {}),
      );
  shot('walk', walk(const Sight()));
  shot('walk_person', walk(const Sight(metres: 2.1, thing: 'Person')));
  shot('walk_stop', walk(const Sight(metres: .9)));
  shot('home', const HomeScreen());
  shot('home_dark', const HomeScreen(), dark: true);
  shot('aim_left', aim(Aim.left));
  shot('aim_still', aim(Aim.holdStill));
  shot('aim_dark', aim(Aim.tooDark));
  for (final value in [10, 20, 50, 100, 200, 500, 2000]) {
    shot('note_$value', AnswerScreen(value: value, again: again));
  }
  shot('bus', BusScreen(answer: BusAnswer('102', [vellore, chennai]), again: again));
  const eldoper = Medicine('Eldoper', ['Loperamide'], sure: true);
  const maybe = Medicine('', ['Paracetamol', 'Thiocolchicoside', 'Aceclofenac'], sure: false);
  final today = DateTime(2027, 1, 1);
  shot('medicine', MedicineScreen(answer: const MedicineAnswer(eldoper, Expiry(2029, 10)), today: today, again: again));
  shot('medicine_expired', MedicineScreen(answer: const MedicineAnswer(eldoper, Expiry(2026, 12)), today: today, again: again));
  shot('medicine_maybe', MedicineScreen(answer: const MedicineAnswer(maybe, null), today: today, again: again), dark: true);
  const shopSign = SignText(['\u0B95\u0BCB\u0BB5\u0BBF\u0BB2\u0BCD\u0BB5\u0BC6\u0BA3\u0BCD\u0BA3\u0BBF', 'KOVILVENNI', 'NH-67']);
  const notice = SignText(['PLEASE TAKE CARE OF INTREST', 'ON YOUR BAGS, JEWELS & BELONGS,', 'WHEN YOU ARE IN A SURGING CROWD.',
    'TRICHY CITY POLICE REQUEST YOU', '100', '200'], missing: true);
  shot('read', TextScreen(answer: shopSign, again: again));
  shot('read_notice', TextScreen(answer: notice, again: again), dark: true);
  shot('around', SceneScreen(found: const ['People', 'Bicycle', 'Road', 'Cow'], again: again));
  shot('around_dark', SceneScreen(found: const ['Two-wheeler', 'Footpath', 'Gas cylinder', 'Tree', 'Building', 'Signboard'], again: again), dark: true);
  shot('bus_no_number', BusScreen(answer: BusAnswer(null, [vellore, chennai]), again: again), dark: true);
  shot('not_sure', MessageScreen(title: Words.notSure, help: const Line(Words.notSureHelp), again: again));
  shot('tablets', const TabletsScreen());
  shot('add_tablet', const AddTabletScreen());
  shot('settings', const SettingsScreen());
  shot('home_window', const HomeScreen(), window: const Size(1040, 640));
  shot('note_window', AnswerScreen(value: 2000, again: again), dark: true, window: const Size(1040, 640));
  shot('settings_dark', const SettingsScreen(), dark: true);
  shot('tablets_dark', const TabletsScreen(), dark: true);

  // Low vision needs a contrast of 7:1 (WCAG "AAA"). It is measured on the drawn picture, because the sea shines through.
  for (final (dark, veil) in const [(true, false), (true, true), (false, false), (false, true)]) {
    testWidgets('words on glass are easy to read, dark: $dark, veil: $veil', (tester) async {
      final key = GlobalKey();
      final panes = Column(children: [
        for (var i = 0; i < 6; i++) const Expanded(child: Glass(radius: 36, child: SizedBox.expand())),
      ]);
      await show(tester, await fakeApp(dark: dark), RepaintBoundary(key: key, child: SeaScreen(veil: veil, child: panes)));
      final image = (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImageSync();
      final bytes = (await tester.runAsync(() => image.toByteData()))!;
      final ink = (dark ? white : deep).computeLuminance() + .05;
      final found = <double>[];
      for (var y = 0; y < image.height; y += 3) {
        final inPane = (y / image.height * 6) % 1;
        if (inPane < .15 || inPane > .85) continue; // no words on the rim
        for (var x = 20; x < image.width - 20; x += 3) {
          final at = (y * image.width + x) * 4;
          final dot = Color.fromARGB(255, bytes.getUint8(at), bytes.getUint8(at + 1), bytes.getUint8(at + 2));
          final light = dot.computeLuminance() + .05;
          found.add(light > ink ? light / ink : ink / light);
        }
      }
      found.sort();
      debugPrint('contrast: lowest ${found.first.toStringAsFixed(1)}, middle ${found[found.length ~/ 2].toStringAsFixed(1)}');
      expect(found.first, greaterThan(7));
    });
  }
}
