import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vision_assist/app_model.dart';
import 'package:vision_assist/look/aim_view.dart';
import 'package:vision_assist/look/aimer.dart';
import 'package:vision_assist/main.dart';
import 'package:vision_assist/screens/add_tablet_screen.dart';
import 'package:vision_assist/screens/answer_screen.dart';
import 'package:vision_assist/screens/home_screen.dart';
import 'package:vision_assist/screens/message_screen.dart';
import 'package:vision_assist/screens/settings_screen.dart';
import 'package:vision_assist/screens/tablets_screen.dart';
import 'package:vision_assist/screens/voice_screen.dart';
import 'package:vision_assist/speech.dart';
import 'package:vision_assist/words.dart';

import 'fakes.dart';

/// The app in a window on a Windows computer, used only with the keyboard.
void main() {
  void onWindows(String name, WidgetTesterCallback test) => testWidgets(name, (tester) async {
        tester.platformDispatcher.semanticsEnabledTestValue = false; // no screen reader runs
        addTearDown(tester.platformDispatcher.clearSemanticsEnabledTestValue);
        await test(tester);
      }, variant: TargetPlatformVariant.only(TargetPlatform.windows), semanticsEnabled: false);

  Future<void> open(WidgetTester tester, AppModel app, {Widget? screen, Size window = const Size(1280, 720)}) async {
    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(VisionAssist(model: app, home: screen));
    await tester.pumpAndSettle();
  }

  onWindows('the keys 1 to 4 choose the voice', (tester) async {
    final app = await fakeApp(lang: null);
    await open(tester, app);
    expect(app.said, List.filled(4, Words.pressKey));
    await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
    await tester.pumpAndSettle();
    expect(app.lang, Lang.hindi);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  onWindows('Tab says where you are, Enter opens it, Escape goes back', (tester) async {
    final app = await fakeApp(scene: FakeScene(inside: false));
    await open(tester, app);
    for (var i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.pumpAndSettle();
    expect(app.said, ['Money', 'Bus', 'Medicine', 'Read', 'Around me']);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(MessageScreen), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(MessageScreen), findsNothing);
    expect(app.said, contains('Home'));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape); // there is nothing behind the home screen
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  onWindows('there is no light, so the button takes the photo', (tester) async {
    var photos = 0;
    final app = await fakeApp();
    final view = AimView(
        aim: Aim.holdStill, preview: const ColoredBox(color: Colors.black), lightOn: false,
        onTakeNow: () => photos++, onStop: () {}, onLight: null);
    await open(tester, app, screen: Scaffold(body: view));
    expect(find.text(Words.lightOn), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(photos, 1);
  });

  onWindows('nothing overflows in a small window, also with large text', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = await fakeApp(tablets: true);
    void again(BuildContext _) {}
    for (final scale in const [1.0, 1.5]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      for (final screen in [
        const VoiceScreen(), const HomeScreen(), const TabletsScreen(), const AddTabletScreen(), const SettingsScreen(),
        AnswerScreen(value: 2000, again: again),
        MessageScreen(title: Words.notSure, help: const Line(Words.notSureHelp), again: again),
      ]) {
        await open(tester, app, screen: screen, window: const Size(1040, 640));
        expect(tester.takeException(), isNull, reason: '$screen, text x $scale');
      }
    }
  });
}
