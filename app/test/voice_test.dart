import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vision_assist/device/voice.dart';
import 'package:vision_assist/speech.dart';
import 'package:vision_assist/words.dart';

import 'fakes.dart';

/// Plays the part of a phone or a computer: it has some voices, and writes down what one would hear.
class PretendDevice {
  PretendDevice(this.voices, {this.playsClips = true, this.finishes = true}) {
    _answer('flutter_tts', _speech);
    _answer('xyz.luan/audioplayers.global', (_) => null);
    _answer('xyz.luan/audioplayers', _player);
    _answer('plugins.flutter.io/path_provider', (_) => Directory.systemTemp.path);
    _events('xyz.luan/audioplayers.global/events', (_) {});
  }

  final List<String> voices;
  final bool playsClips;

  /// False: a sound never reports its end.
  final bool finishes;
  final heard = <String>[];

  String? _language, _clip;
  MockStreamHandlerEventSink? _sink;
  static final _messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void _answer(String channel, Object? Function(MethodCall) answer) =>
      _messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async => answer(call));

  void _events(String channel, void Function(MockStreamHandlerEventSink) onListen) => _messenger.setMockStreamHandler(
      EventChannel(channel), MockStreamHandler.inline(onListen: (_, sink) => onListen(sink)));

  Object? _speech(MethodCall call) {
    switch (call.method) {
      case 'isLanguageInstalled':
        return voices.contains(call.arguments);
      case 'getLanguages':
        return voices;
      case 'setLanguage':
        _language = call.arguments as String;
      case 'speak':
        final said = call.arguments;
        heard.add('$_language: ${said is Map ? said['text'] : said}');
        if (finishes) scheduleMicrotask(() => _tell('speak.onComplete'));
    }
    return 1;
  }

  void _tell(String event) => _messenger.handlePlatformMessage(
      'flutter_tts', const StandardMethodCodec().encodeMethodCall(MethodCall(event)), (_) {});

  Object? _player(MethodCall call) {
    final about = call.arguments as Map;
    switch (call.method) {
      case 'create':
        _events('xyz.luan/audioplayers/events/${about['playerId']}', (sink) => _sink = sink);
      case 'setSourceUrl':
        if (!playsClips) throw PlatformException(code: 'no sound');
        final file = File(about['url'] as String);
        expect(file.lengthSync(), greaterThan(1000));
        _clip = file.uri.pathSegments.reversed.take(2).toList().reversed.join('/');
        _sink!.success({'event': 'audio.onPrepared', 'value': true});
      case 'resume':
        heard.add(_clip!);
        if (finishes) scheduleMicrotask(() => _sink!.success({'event': 'audio.onComplete'}));
    }
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  String inTamil(String english) => sentences.text([Line(english)], Lang.tamil);

  test('a phone with a Tamil voice speaks Tamil', () async {
    final device = PretendDevice(['en-IN', 'ta-IN']);
    final voice = DeviceVoice(sentences);
    expect(await voice.use(Lang.tamil, 0.5), VoiceKind.device);
    await voice.say(const [Line(Words.tooDark)]);
    expect(device.heard, ['ta-IN: ${inTamil(Words.tooDark)}']);
  });

  test('without a Tamil voice the recordings are played, and names are read by the English voice', () async {
    final device = PretendDevice(['en-IN']);
    final voice = DeviceVoice(sentences);
    expect(await voice.use(Lang.tamil, 0.5), VoiceKind.recorded);
    await voice.say([const Line(Words.removeQuestion, 'Dolo 650'), Line(Words.clock(20 * 60))]);
    expect(device.heard, ['en-IN: Dolo 650', 'ta/remove_x.mp3', 'ta/night.mp3', 'ta/8_o_clock.mp3']);
    await voice.use(Lang.malayalam, 0.5);
    await voice.say([Line(Words.rupees(500))]);
    expect(device.heard.last, 'ml/500_rupees.mp3');
  });

  test('if a recording cannot be played, the English voice says it', () async {
    final device = PretendDevice(['en-US'], playsClips: false);
    final voice = DeviceVoice(sentences);
    await voice.use(Lang.tamil, 0.5);
    await voice.say(const [Line(Words.tooDark)]);
    await voice.say(const [Line(Words.left)]);
    expect(device.heard, ['en-US: Too dark', 'en-US: Left']);
  });

  test('a missing Hindi voice is replaced by English', () async {
    final device = PretendDevice(['en-GB']);
    final voice = DeviceVoice(sentences);
    expect(await voice.use(Lang.hindi, 0.5), VoiceKind.none);
    await voice.say(const [Line(Words.home)]);
    expect(device.heard, ['en-GB: Home']);
  });

  test('on Windows the list of voices decides', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    PretendDevice(['en-US', 'hi-IN']);
    final voice = DeviceVoice(sentences);
    expect(await voice.use(Lang.hindi, 0.5), VoiceKind.device);
    expect(await voice.use(Lang.malayalam, 0.5), VoiceKind.recorded);
  });

  test('the language that the user presses wins over the one that is being tried', () async {
    final device = PretendDevice(['en-US', 'ta-IN']);
    final voice = DeviceVoice(sentences);
    final tried = voice.use(Lang.english, 0.5); // takes longer: en-US is the third English voice to look for
    await voice.use(Lang.tamil, 0.5);
    await tried;
    await voice.say(const [Line(Words.chosen)]);
    expect(device.heard, ['ta-IN: ${inTamil(Words.chosen)}']);
  });

  test('a new sentence cuts off the old one', () async {
    final device = PretendDevice(['en-IN'], finishes: false);
    final voice = DeviceVoice(sentences);
    await voice.use(Lang.tamil, 0.5);
    final old = voice.say(const [Line(Words.left), Line(Words.tooDark)]);
    while (device.heard.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    unawaited(voice.say(const [Line(Words.right)]));
    await old;
    while (device.heard.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(device.heard, ['ta/left.mp3', 'ta/right.mp3']);
  });
}
