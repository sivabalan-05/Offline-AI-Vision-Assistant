import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_model.dart';
import 'design/palette.dart';
import 'design/sea.dart';
import 'device/device.dart';
import 'device/pulse.dart';
import 'device/reminders.dart';
import 'device/store.dart';
import 'device/voice.dart';
import 'read/bus/bus_reader.dart';
import 'read/medicine/medicine_reader.dart';
import 'read/scene/scene_reader.dart';
import 'read/text/sign_reader.dart';
import 'read/models.dart';
import 'read/money_reader.dart';
import 'screens/home_screen.dart';
import 'screens/voice_screen.dart';
import 'speech.dart';
import 'walk/way_finder.dart';
import 'words.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]); // for phones, a computer ignores it
  final sentences = await Sentences.load();
  final reminders = DeviceReminders();
  await reminders.start();
  final models = OnnxModels(); // Bus, Medicine and Read share the text readers
  final model = AppModel(
    sentences: sentences,
    store: await SqliteStore.open(),
    voice: DeviceVoice(sentences),
    pulse: pulseForThisDevice(),
    reminders: reminders,
    money: OnnxMoneyReader(),
    bus: OnDeviceBusReader(models),
    medicine: OnDeviceMedicineReader(models),
    signs: OnDeviceSignReader(models),
    scene: OnDeviceSceneReader(),
    way: OnDeviceWayFinder(models),
  );
  await model.load();
  await Sea.load();
  runApp(VisionAssist(model: model));
  if (model.lang != null && !readerOn) unawaited(model.say(Words.home)); // so a blind user knows that the app is open
}

class VisionAssist extends StatelessWidget {
  const VisionAssist({super.key, required this.model, this.home});

  final AppModel model;

  /// Tests open one screen directly.
  final Widget? home;

  static final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => App(
        model: model,
        child: Builder(builder: (context) {
          final dark = App.of(context).dark ?? MediaQuery.platformBrightnessOf(context) == Brightness.dark;
          return Skin(
            dark: dark,
            child: MaterialApp(
              title: 'Vision Assist',
              debugShowCheckedModeBanner: false,
              theme: themeFor(dark: dark),
              navigatorKey: _navigator,
              navigatorObservers: [routes],
              // On a computer the Escape key goes back.
              builder: (context, child) => CallbackShortcuts(
                bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => _navigator.currentState?.maybePop()},
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
                  child: child!,
                ),
              ),
              home: home ?? const _Start(),
            ),
          );
        }),
      );
}

class _Start extends StatelessWidget {
  const _Start();

  @override
  Widget build(BuildContext context) => App.of(context).lang == null ? const VoiceScreen() : const HomeScreen();
}
