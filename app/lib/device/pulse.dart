import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'device.dart';

/// What the hand feels. Two signs: one firm push means "go", a quick row of small taps means "stop, take care".
class Pulse {
  /// The finger moved on to another word.
  Future<void> edge() => HapticFeedback.selectionClick();

  Future<void> go() => count(1);

  Future<void> care() => count(4, gap: const Duration(milliseconds: 70), strong: false);

  /// One push for each raised line on a rupee note.
  Future<void> count(int times, {Duration gap = const Duration(milliseconds: 220), bool strong = true}) async {
    for (var i = 0; i < times; i++) {
      if (i > 0) await Future<void>.delayed(gap);
      await (strong ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact());
    }
  }
}

/// A computer cannot vibrate, so it plays a low tone for a firm push and a soft click for a tap.
class TonePulse extends Pulse {
  final _player = AudioPlayer();

  @override
  Future<void> edge() => count(1, strong: false);

  @override
  Future<void> count(int times, {Duration gap = const Duration(milliseconds: 220), bool strong = true}) async {
    try {
      await _player.play(BytesSource(tones(times, gap: gap, strong: strong), mimeType: 'audio/wav'));
    } catch (e) {
      debugPrint('No tone: $e');
    }
  }
}

Pulse pulseForThisDevice() => onComputer ? TonePulse() : Pulse();

/// A small WAV file with all the tones in it, so the time between them is exact.
Uint8List tones(int times, {required Duration gap, required bool strong}) {
  const rate = 22050;
  final pitch = strong ? 196 : 1250, seconds = strong ? 0.13 : 0.03, loudness = strong ? 0.5 : 0.2;
  final step = rate * gap.inMilliseconds ~/ 1000, length = (rate * seconds).round();
  final samples = Int16List(step * (times - 1) + length + rate ~/ 10); // and a little silence at the end
  for (var tone = 0; tone < times; tone++) {
    for (var i = 0; i < length; i++) {
      final angle = 2 * pi * pitch * i / rate;
      // Two higher notes on top, because small laptop speakers cannot play the low one well.
      final wave = (sin(angle) + sin(2 * angle) / 2 + sin(3 * angle) / 4) / 1.75;
      final fade = min(1, i / 120) * (1 - i / length); // starts and ends softly, without a crack
      samples[tone * step + i] = (wave * fade * loudness * 32767).round();
    }
  }
  final sound = samples.buffer.asUint8List();
  final head = ByteData(44)
    ..setUint32(0, 0x52494646) // "RIFF"
    ..setUint32(4, 36 + sound.length, Endian.little)
    ..setUint32(8, 0x57415645) // "WAVE"
    ..setUint32(12, 0x666D7420) // "fmt "
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // plain samples
    ..setUint16(22, 1, Endian.little) // one channel
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little)
    ..setUint32(36, 0x64617461) // "data"
    ..setUint32(40, sound.length, Endian.little);
  return Uint8List.fromList([...head.buffer.asUint8List(), ...sound]);
}
