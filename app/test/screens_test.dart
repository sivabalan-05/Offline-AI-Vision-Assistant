import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vision_assist/app_model.dart';
import 'package:vision_assist/device/voice.dart';
import 'package:vision_assist/main.dart';
import 'package:vision_assist/screens/add_tablet_screen.dart';
import 'package:vision_assist/read/bus/bus_reader.dart';
import 'package:vision_assist/screens/answer_screen.dart';
import 'package:vision_assist/screens/bus_screen.dart';
import 'package:vision_assist/screens/home_screen.dart';
import 'package:vision_assist/screens/settings_screen.dart';
import 'package:vision_assist/screens/tablets_screen.dart';
import 'package:vision_assist/screens/voice_screen.dart';
import 'package:vision_assist/speech.dart';
import 'package:vision_assist/words.dart';

import 'fakes.dart';

/// Shows one screen on a phone of 390 x 844 points (iPhone 12).
Future<void> show(WidgetTester tester, AppModel app, [Widget? screen]) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(VisionAssist(model: app, home: screen));
  await tester.pump(); // a movement starts with the next frame
  await tester.pump(const Duration(seconds: 5));
}

void main() {
  testWidgets('the first screen asks in all four languages, and a corner opens the app', (tester) async {
    final app = await fakeApp(lang: null);
    await show(tester, app);
    expect(app.said, List.filled(4, Words.touchCorner));
    await tester.tap(find.text('Malayalam'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect((app.voice as FakeVoice).lang, Lang.malayalam);
    expect(app.said.last, Words.chosen);
    expect(find.text('Money'), findsOneWidget); // the screen stays English
  });

  testWidgets('a mode without a model says so and never gives an answer', (tester) async {
    final app = await fakeApp(scene: FakeScene(inside: false));
    await show(tester, app);
    await tester.tap(find.bySemanticsLabel('Around me'));
    await tester.pumpAndSettle();
    expect(app.said, containsAllInOrder([Words.gettingReady, '${Words.noSceneModel} ${Words.noModelHelp}']));
    expect(app.felt.soft, 4);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(app.said.last, 'Home');
  });

  testWidgets('sliding a finger reads the words but opens nothing', (tester) async {
    final app = await fakeApp();
    await show(tester, app);
    final finger = await tester.startGesture(tester.getCenter(find.text('Money')));
    await finger.moveTo(tester.getCenter(find.text('Bus')));
    await finger.moveTo(tester.getCenter(find.text('Medicine')));
    await finger.up();
    await tester.pumpAndSettle();
    expect(app.said, containsAllInOrder(['Bus', 'Medicine']));
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('the answer is spoken, and spoken again on touch, with one push and one dot for each raised line', (tester) async {
    final app = await fakeApp();
    await show(tester, app, AnswerScreen(value: 500, again: (_) {}));
    expect(app.felt.firm, 5);
    final dots = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is EdgeDots);
    expect(dots, paintsExactlyCountTimes(#drawCircle, 5));
    await tester.tap(find.bySemanticsLabel('500 rupees'));
    await tester.pump(const Duration(seconds: 3));
    expect(app.said, ['500 rupees', '500 rupees']);
  });

  testWidgets('a bus answer says the number, the places and to ask someone; a doubtful number is not guessed', (tester) async {
    final app = await fakeApp();
    await show(tester, app, BusScreen(answer: BusAnswer('157', [vellore]), again: (_) {}));
    expect(app.said, ['Bus number 157 On the board: Vellore Ask someone to be sure']);
    expect(find.text('157'), findsOneWidget);
    await show(tester, app, BusScreen(key: UniqueKey(), answer: BusAnswer(null, [vellore]), again: (_) {}));
    expect(app.said.last, 'Number not clear On the board: Vellore Ask someone to be sure');
  });

  testWidgets('a 1-0-1 tablet gives a morning and a night reminder', (tester) async {
    final reminders = FakeReminders();
    final app = await fakeApp(reminders: reminders);
    await show(tester, app, const AddTabletScreen());
    await tester.tap(find.bySemanticsLabel('Save'));
    await tester.pump(const Duration(seconds: 1));
    expect(app.said.last, Words.nameMissing);
    expect(app.doses, isEmpty);
    await tester.enterText(find.byType(TextField), 'Dolo 650');
    await tester.tap(find.bySemanticsLabel('Save'));
    await tester.pumpAndSettle();
    expect([for (final d in app.doses) d.minutes], [480, 1200]);
    expect(reminders.waiting.values, everyElement('Time for Dolo 650'));
  });

  testWidgets('switching a part of the day says what is on', (tester) async {
    final app = await fakeApp();
    await show(tester, app, const AddTabletScreen());
    await tester.tap(find.bySemanticsLabel('Noon'));
    await tester.tap(find.bySemanticsLabel('Morning'));
    await tester.pump();
    expect(app.said, ['Add a tablet', 'Noon 1:00 pm', 'Morning Removed']);
  });

  testWidgets('the user is told when the device cannot remind them', (tester) async {
    final app = await fakeApp(reminders: FakeReminders(allowed: false));
    await show(tester, app, const AddTabletScreen());
    await tester.enterText(find.byType(TextField), 'Dolo 650');
    await tester.tap(find.bySemanticsLabel('Save'));
    await tester.pump(const Duration(seconds: 1));
    expect(app.said.last, Words.savedNoReminder);
    expect(find.text(Words.savedNoReminder), findsOneWidget);
  });

  testWidgets('a removed tablet no longer rings', (tester) async {
    final reminders = FakeReminders();
    final app = await fakeApp(tablets: true, reminders: reminders);
    await show(tester, app, const TabletsScreen());
    await tester.tap(find.text('Remove').first);
    await tester.pumpAndSettle();
    expect(app.said.last, 'Remove Dolo 650?');
    await tester.tap(find.text('Remove').last);
    await tester.pumpAndSettle();
    expect(app.said.last, 'Removed');
    expect(app.doses.length, 2);
    expect(reminders.waiting.length, 2);
  });

  testWidgets('the screen reader gets the language of the voice, the eye gets English', (tester) async {
    final app = await fakeApp(lang: Lang.tamil);
    await show(tester, app);
    final money = sentences.text(const [Line('Money')], Lang.tamil);
    expect(money, isNot('Money'));
    expect(find.text('Money'), findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel(money));
    expect(node.getSemanticsData().locale, Lang.tamil.locale);
  });

  testWidgets('without a device voice the labels stay English, so that the screen reader can read them', (tester) async {
    final app = await fakeApp(lang: Lang.tamil, kind: VoiceKind.recorded);
    await show(tester, app);
    expect(find.bySemanticsLabel('Money'), findsOneWidget);
  });

  testWidgets('a missing voice is told in the settings', (tester) async {
    final app = await fakeApp(kind: VoiceKind.none);
    await show(tester, app, const SettingsScreen());
    await tester.tap(find.text('Hindi'));
    await tester.pumpAndSettle();
    expect(app.said.last, Words.noVoice('Hindi'));
    expect(find.text(Words.noVoice('Hindi')), findsOneWidget);
  });

  for (final (name, size, scale) in const [('phone', Size(360, 720), 2.0), ('small phone', Size(320, 568), 1.3)]) {
    testWidgets('nothing overflows on a $name with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = await fakeApp(tablets: true);
      for (final screen in const [VoiceScreen(), HomeScreen(), TabletsScreen(), AddTabletScreen(), SettingsScreen()]) {
        await show(tester, app, screen);
        tester.view.physicalSize = size * 3;
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: '$screen');
      }
    });
  }
}
