import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../speech.dart';

/// Where the voice for a language comes from.
enum VoiceKind {
  /// The device has a voice for it.
  device,

  /// The app plays its own recordings. Only names are read by the English voice.
  recorded,

  /// There is neither, so English is spoken.
  none,
}

/// Speaks out loud. Tests use their own version that only remembers the words.
abstract class Voice {
  Future<VoiceKind> use(Lang lang, double speed);

  /// A new sentence always cuts off the old one, so guidance is never late. Text from a sign is said before the app's own words.
  /// The future ends when the last word was heard, or when something else was said.
  Future<void> say(List<Line> lines);
}

/// Works without internet: the device's own voice, or the recordings in assets/speech/.
/// If one part fails, the next best one speaks. Silence would leave a blind user alone.
class DeviceVoice implements Voice {
  DeviceVoice(this._sentences) {
    _tts.setCompletionHandler(_end);
    _tts.setErrorHandler((_) => _end());
  }

  final Sentences _sentences;
  final _tts = FlutterTts();
  AudioPlayer? _player; // only made for the recordings, so the device's voice does not depend on it

  VoiceKind _kind = VoiceKind.none;
  Lang _lang = Lang.english;
  double _speed = 0.5; // 0.5 is the normal speed
  String? _tag; // the device voice for this language, such as "ta-IN"
  String? _english, _tamil; // the device voices for text on signs
  String? _tagInUse;
  bool _started = false;

  int _choice = 0; // counts the calls of use(): only the newest one counts
  int _turn = 0; // counts the sentences: an old one sees that a new one has begun, and gives up
  Completer<void>? _heard;

  @override
  Future<VoiceKind> use(Lang lang, double speed) async {
    final choice = ++_choice;
    if (!_started) await _start();
    _english ??= await _find(Lang.english);
    final tag = await _find(lang);
    final kind = tag != null ? VoiceKind.device : lang.clips ? VoiceKind.recorded : VoiceKind.none;
    // The first screen tries all languages in turn. The one that the user presses meanwhile must win.
    if (choice == _choice) {
      _lang = lang;
      _speed = speed;
      _tag = tag;
      _kind = kind;
    }
    return kind;
  }

  Future<void> _start() async {
    _started = true;
    AudioPlayer.preparationTimeout = const Duration(seconds: 3);
    try {
      await AudioPlayer.global.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.duckOthers).build());
      // On an iPhone the voice must also be heard when the phone is on silent.
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _tts.setIosAudioCategory(
            IosTextToSpeechAudioCategory.playback, [IosTextToSpeechAudioCategoryOptions.duckOthers]);
      }
    } catch (e) {
      debugPrint('Sound settings not changed: $e');
    }
  }

  /// The first voice that is really on this device. The app must also open when the speech engine
  /// is broken, so after some seconds the answer is "none".
  Future<String?> _find(Lang lang) async {
    try {
      return await _search(lang).timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Voices not found: $e');
      return null;
    }
  }

  Future<String?> _search(Lang lang) async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Android's list also has voices that are not downloaded yet, so ask for each one.
      for (final tag in lang.voices) {
        if (await _tts.isLanguageInstalled(tag) == true) return tag;
      }
      return null;
    }
    final all = [for (final tag in await _tts.getLanguages as List) '$tag'];
    return lang.voices.where(all.contains).firstOrNull;
  }

  @override
  Future<void> say(List<Line> lines) async {
    final turn = ++_turn;
    try {
      _end();
      await Future.wait([_tts.stop(), if (_player != null) _player!.stop()]);
      for (final line in lines.where((line) => line.written)) {
        if (turn != _turn) return;
        await _read(line, turn);
      }
      final own = [for (final line in lines) if (!line.written) line];
      if (own.isNotEmpty && turn == _turn) await _tell(own, turn);
    } catch (e) {
      debugPrint('Not spoken: $e'); // the app goes on, the words are still on the screen
    }
  }

  /// The app's own sentences, in the language of the user.
  Future<void> _tell(List<Line> lines, int turn) async {
    if (_kind != VoiceKind.recorded) {
      final known = _kind == VoiceKind.device;
      return _speak(_sentences.text(lines, known ? _lang : Lang.english), known ? _tag : _english, turn);
    }
    for (final piece in _sentences.pieces(lines)) {
      if (turn != _turn) return;
      final played = _sentences.has(piece) && await _play(piece, turn);
      if (!played) await _speak(piece, _english, turn); // a name, or a recording that did not work
    }
  }

  /// A row from a sign: Tamil with the Tamil voice, all else with the English one. Without a Tamil voice the English voice reads
  /// the Tamil words in English letters.
  Future<void> _read(Line line, int turn) async {
    final tamil = line.tamil == null ? null : _tamil ??= await _find(Lang.tamil);
    await _speak(tamil == null ? line.text : line.tamil!, tamil ?? _english, turn);
  }

  Future<void> _speak(String text, String? tag, int turn) async {
    if (tag != null && tag != _tagInUse) await _tts.setLanguage(_tagInUse = tag);
    await _tts.setSpeechRate(_speed);
    if (turn == _turn) await _hear(() => _tts.speak(text));
  }

  /// Returns false if this device cannot play the recording.
  Future<bool> _play(String sentence, int turn) async {
    try {
      final player = _player ??= AudioPlayer()..onPlayerComplete.listen((_) => _end());
      await player.setSource(AssetSource('speech/${_lang.code}/${clipName(sentence)}'));
      await player.setPlaybackRate(0.5 + _speed);
      if (turn == _turn) await _hear(player.resume);
      return true;
    } catch (e) {
      debugPrint('Recording not played: $e');
      _player = null; // the next one starts afresh
      return turn != _turn; // nobody waits for an old sentence any more
    }
  }

  /// Starts a sound and waits for its end. If the device never reports the end, 15 seconds are enough.
  Future<void> _hear(Future<void> Function() start) async {
    final heard = _heard = Completer<void>();
    await start();
    await heard.future.timeout(const Duration(seconds: 15), onTimeout: () {});
  }

  void _end() {
    if (_heard?.isCompleted == false) _heard!.complete();
  }
}
