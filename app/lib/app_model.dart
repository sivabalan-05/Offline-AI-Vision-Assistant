import 'dart:async';

import 'package:flutter/widgets.dart';

import 'device/device.dart';
import 'device/pulse.dart';
import 'device/reminders.dart';
import 'device/store.dart';
import 'device/voice.dart';
import 'read/bus/bus_reader.dart';
import 'read/medicine/medicine_reader.dart';
import 'read/money_reader.dart';
import 'read/scene/scene_reader.dart';
import 'read/text/sign_reader.dart';
import 'speech.dart';
import 'tablets/dose.dart';
import 'walk/way_finder.dart';
import 'words.dart';

/// Everything the screens share: settings, tablet times and the parts of the device we use.
class AppModel extends ChangeNotifier {
  AppModel({
    required this.sentences,
    required this.store,
    required this.voice,
    required this.pulse,
    required this.reminders,
    required this.money,
    required this.bus,
    required this.medicine,
    required this.signs,
    required this.scene,
    required this.way,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Sentences sentences;
  final Store store;
  final Voice voice;
  final Pulse pulse;
  final Reminders reminders;
  final MoneyReader money;
  final BusReader bus;
  final MedicineReader medicine;
  final SignReader signs;
  final SceneReader scene;
  final WayFinder way;
  final DateTime Function() _now;

  static const slowest = 0.2, fastest = 0.9;

  Lang? lang; // the language of the voice, null until the user has chosen
  VoiceKind kind = VoiceKind.device;
  bool? dark; // null follows the device
  double speed = 0.5;
  List<Dose> doses = [];
  Set<int> taken = {};

  Dose? get next => nextDose(doses, taken);
  DateTime get now => _now();
  String get _today => dayKey(_now());

  Future<void> load() async {
    final saved = await store.settings();
    lang = Lang.values.where((l) => l.code == saved['lang']).firstOrNull;
    dark = switch (saved['dark']) { 'yes' => true, 'no' => false, _ => null };
    speed = double.tryParse(saved['speed'] ?? '') ?? speed;
    if (lang != null) kind = await voice.use(lang!, speed);
    await refreshDay();
    unawaited(_remindAll());
  }

  /// Every start sets all reminders again. Windows cannot repeat them by itself, and on a phone
  /// the user may have allowed notifications only after adding a tablet.
  Future<void> _remindAll() async {
    for (final dose in doses) {
      await _remind(dose);
    }
  }

  /// Read the doses again. Also called when the app comes back, because the day may have changed.
  Future<void> refreshDay() async {
    doses = await store.doses();
    taken = await store.takenOn(_today);
    notifyListeners();
  }

  // ---------- The voice ----------

  /// Says one text from [Words] in the chosen language. [x] is the word or name for its {x}.
  Future<void> say(String sentence, [String? x]) => voice.say([Line(sentence, x)]);

  /// The language of the labels that TalkBack and VoiceOver read. On a computer the screen reader has
  /// its own English voice, and a phone without this voice could not read the letters.
  Lang get labelLang => kind == VoiceKind.device && !onComputer ? lang ?? Lang.english : Lang.english;

  String label(List<Line> lines) => sentences.text(lines, labelLang);

  Future<void> chooseLang(Lang choice) async {
    lang = choice;
    kind = await voice.use(choice, speed);
    notifyListeners();
    await store.saveSetting('lang', choice.code);
    await say(kind == VoiceKind.none ? Words.noVoice(choice.label) : Words.chosen);
  }

  Future<void> changeSpeed(double step) async {
    speed = (speed + step).clamp(slowest, fastest);
    await store.saveSetting('speed', speed.toStringAsFixed(2));
    await voice.use(lang ?? Lang.english, speed);
    await say(Words.speedSample);
  }

  Future<void> chooseDark(bool choice) async {
    dark = choice;
    notifyListeners();
    await store.saveSetting('dark', choice ? 'yes' : 'no');
  }

  // ---------- Tablet times ----------

  /// Saves one dose per time. Returns false if the device will not be able to remind the user.
  Future<bool> addTablet(String name, List<int> times) async {
    final added = [for (final minutes in times) await store.addDose(name, minutes)];
    await refreshDay();
    if (!await reminders.allow()) return false;
    var allSet = true;
    for (final dose in added) {
      if (!await _remind(dose)) allSet = false;
    }
    return allSet;
  }

  Future<bool> _remind(Dose dose) async {
    try {
      await reminders.set(dose, Line(Words.timeFor, dose.name).text);
      return true;
    } catch (e) {
      debugPrint('Reminder not set: $e');
      return false;
    }
  }

  Future<void> removeDose(Dose dose) async {
    await reminders.cancel(dose.id);
    await store.removeDose(dose.id);
    await refreshDay();
  }

  Future<void> toggleTaken(Dose dose) async {
    final now = !taken.contains(dose.id);
    await store.setTaken(dose.id, _today, taken: now);
    await refreshDay();
    await say(now ? Words.taken : Words.notTaken);
  }
}

/// Gives the model to every screen, and redraws them when it changes.
class App extends InheritedNotifier<AppModel> {
  const App({super.key, required AppModel model, required super.child}) : super(notifier: model);

  static AppModel of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<App>()!.notifier!;

  /// For use outside of build, where no redraw is wanted.
  static AppModel read(BuildContext context) => context.getInheritedWidgetOfExactType<App>()!.notifier!;
}
