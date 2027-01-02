import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:vision_assist/app_model.dart';
import 'package:vision_assist/device/pulse.dart';
import 'package:vision_assist/device/reminders.dart';
import 'package:vision_assist/device/store.dart';
import 'package:vision_assist/device/voice.dart';
import 'package:vision_assist/read/bus/bus_reader.dart';
import 'package:vision_assist/read/bus/place_match.dart';
import 'package:vision_assist/read/medicine/medicine_reader.dart';
import 'package:vision_assist/read/money_reader.dart';
import 'package:vision_assist/read/picture.dart';
import 'package:vision_assist/read/scene/scene_reader.dart';
import 'package:vision_assist/read/text/arrange.dart';
import 'package:vision_assist/read/text/sign_reader.dart';
import 'package:vision_assist/speech.dart';
import 'package:vision_assist/tablets/dose.dart';
import 'package:vision_assist/walk/way_finder.dart';

/// The real table of spoken sentences.
final sentences =
    Sentences(jsonDecode(File('assets/speech/sentences.json').readAsStringSync()) as Map<String, dynamic>);

/// Stand-ins for the parts of a real device.
class FakeVoice implements Voice {
  FakeVoice({this.kind = VoiceKind.device});
  final VoiceKind kind;
  final said = <String>[]; // in English, as on the screen
  Lang? lang;
  @override
  Future<VoiceKind> use(Lang lang, double speed) async {
    this.lang = lang;
    return kind;
  }

  @override
  Future<void> say(List<Line> lines) async => said.add([for (final line in lines) line.text].join(' '));
}

class FakePulse extends Pulse {
  int firm = 0, soft = 0;
  @override
  Future<void> edge() async => soft++;
  @override
  Future<void> count(int times, {Duration gap = Duration.zero, bool strong = true}) async =>
      strong ? firm += times : soft += times;
}

class FakeReminders implements Reminders {
  FakeReminders({this.allowed = true});
  final bool allowed;
  final waiting = <int, String>{};
  @override
  Future<void> start() async {}
  @override
  Future<bool> allow() async => allowed;
  @override
  Future<void> set(Dose dose, String message) async => waiting[dose.id] = message;
  @override
  Future<void> cancel(int doseId) async => waiting.remove(doseId);
}

class FakeStore implements Store {
  final _settings = <String, String>{};
  final _doses = <Dose>[];
  final _taken = <(int, String)>{};
  int _lastId = 0;
  @override
  Future<Map<String, String>> settings() async => _settings;
  @override
  Future<void> saveSetting(String name, String value) async => _settings[name] = value;
  @override
  Future<List<Dose>> doses() async => [..._doses]..sort((a, b) => a.minutes.compareTo(b.minutes));
  @override
  Future<Dose> addDose(String name, int minutes) async {
    final dose = Dose(id: ++_lastId, name: name, minutes: minutes);
    _doses.add(dose);
    return dose;
  }

  @override
  Future<void> removeDose(int id) async => _doses.removeWhere((d) => d.id == id);
  @override
  Future<Set<int>> takenOn(String day) async => {for (final (id, d) in _taken) if (d == day) id};
  @override
  Future<void> setTaken(int doseId, String day, {required bool taken}) async =>
      taken ? _taken.add((doseId, day)) : _taken.remove((doseId, day));
}

class FakeMoney implements MoneyReader {
  @override
  Future<bool> prepare() async => true;
  @override
  Future<int?> read(File photo) async => 500;
}

/// A place with its Tamil name.
final vellore = Place('Vellore', '\u0BB5\u0BC7\u0BB2\u0BC2\u0BB0\u0BCD', .8, const ['vellore']);

class FakeBus implements BusReader {
  @override
  Future<bool> prepare() async => true;
  @override
  Future<Point<double>?> find(Picture frame) async => null;
  @override
  Future<BusAnswer?> read(File photo) async => null;
}

class FakeMedicine implements MedicineReader {
  @override
  Future<bool> prepare() async => true;
  @override
  Future<MedicineAnswer?> read(File photo) async => null;
}

class FakeSigns implements SignReader {
  @override
  Future<bool> prepare() async => true;
  @override
  Future<SignText?> read(File photo) async => null;
}

class FakeScene implements SceneReader {
  FakeScene({this.inside = true});
  final bool inside;
  @override
  bool get ready => false;
  @override
  Future<bool> prepare() async => inside;
  @override
  Future<List<String>> read(File photo) async => [];
}

class FakeWay implements WayFinder {
  FakeWay({this.inside = true});
  final bool inside;
  @override
  Future<bool> prepare() async => inside;
  @override
  Future<Sight> look(Picture picture, {required double near}) async => const Sight();
}

Future<AppModel> fakeApp({
  Lang? lang = Lang.english,
  VoiceKind kind = VoiceKind.device,
  bool dark = false,
  bool tablets = false,
  Reminders? reminders,
  SceneReader? scene,
  WayFinder? way,
}) async {
  final app = AppModel(
    sentences: sentences,
    store: FakeStore(),
    voice: FakeVoice(kind: kind),
    pulse: FakePulse(),
    reminders: reminders ?? FakeReminders(),
    money: FakeMoney(),
    bus: FakeBus(),
    medicine: FakeMedicine(),
    signs: FakeSigns(),
    scene: scene ?? FakeScene(),
    way: way ?? FakeWay(),
    now: () => DateTime(2026, 12, 25, 10),
  );
  if (lang != null) await app.chooseLang(lang);
  await app.chooseDark(dark);
  if (tablets) {
    await app.addTablet('Dolo 650', [480, 1200]);
    await app.addTablet('Shelcal', [780]);
    await app.toggleTaken(app.doses.first);
  }
  app.said.clear();
  return app;
}

extension Heard on AppModel {
  List<String> get said => (voice as FakeVoice).said;
  FakePulse get felt => pulse as FakePulse;
}
