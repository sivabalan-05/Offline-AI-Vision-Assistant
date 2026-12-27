import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_10y.dart' as zones;
import 'package:timezone/timezone.dart' as tz;
import 'package:vision_assist/device/pulse.dart';
import 'package:vision_assist/device/reminders.dart';
import 'package:vision_assist/look/aimer.dart';
import 'package:vision_assist/look/frame_meter.dart';
import 'package:vision_assist/read/note_model.dart';
import 'package:vision_assist/tablets/dose.dart';
import 'package:vision_assist/words.dart';

/// A grey picture with a striped patch, like a note lying on a table.
FrameReading patchAt(int left, int top) {
  const side = 200;
  final bytes = Uint8List(side * side)..fillRange(0, side * side, 120);
  for (var y = top; y < top + 60; y++) {
    for (var x = left; x < left + 60; x++) {
      bytes[y * side + x] = (x ~/ 5).isEven ? 30 : 230;
    }
  }
  return measure(bytes, width: side, height: side, rowBytes: side);
}

Aim settle(FrameReading r, {int frames = 3}) {
  final aimer = Aimer();
  var aim = Aim.searching;
  for (var i = 0; i < frames; i++) {
    aim = aimer.step(r);
  }
  return aim;
}

void main() {
  group('aiming', () {
    test('points to where the note is', () {
      expect(settle(patchAt(5, 70)), Aim.left);
      expect(settle(patchAt(135, 70)), Aim.right);
      expect(settle(patchAt(70, 5)), Aim.up);
      expect(settle(patchAt(70, 135)), Aim.down);
    });

    test('takes the photo only after several still frames', () {
      expect(settle(patchAt(70, 70), frames: 3), Aim.holdStill);
      expect(settle(patchAt(70, 70), frames: 6), Aim.ready);
    });

    test('says when it is dark, and when nothing is there', () {
      final dark = measure(Uint8List(100 * 100), width: 100, height: 100, rowBytes: 100);
      final wall = measure(Uint8List(100 * 100)..fillRange(0, 10000, 140), width: 100, height: 100, rowBytes: 100);
      expect(settle(dark), Aim.tooDark);
      expect(settle(wall, frames: 9), Aim.searching);
    });

    test('turns the sideways Android frame upright', () {
      // The sensor lies on its side: what is at its left edge is at the top of the upright picture.
      expect(settle(patchAt(5, 70).turned(1)), Aim.up);
      expect(settle(patchAt(70, 5).turned(1)), Aim.right);
    });

    test('on a computer the note moves, so up and down change places', () {
      expect(settle(patchAt(70, 5).forMovingNote), Aim.down);
      expect(settle(patchAt(70, 135).forMovingNote), Aim.up);
      expect(settle(patchAt(5, 70).forMovingNote), Aim.left);
    });
  });

  group('rupee notes', () {
    test('gives a value only when the model is sure', () {
      expect(noteFrom([0, 0, 0, 0, 0, .95, 0, .05]), 500);
      expect(noteFrom([0, 0, 0, 0, .3, .7, 0, 0]), null);
    });
    test('no note in the photo is never a value', () => expect(noteFrom([0, 0, 0, 0, 0, 0, 0, 1]), null));
  });

  group('tablet times', () {
    const morning = Dose(id: 1, name: 'A', minutes: 480), night = Dose(id: 2, name: 'B', minutes: 1200);
    test('shows the first tablet that is not taken', () {
      expect(nextDose([night, morning], {})!.id, 1);
      expect(nextDose([night, morning], {1})!.id, 2);
      expect(nextDose([night, morning], {1, 2})!.id, 1);
      expect(nextDose([], {}), null);
    });
    test('reminds today if the time is still to come, else tomorrow', () {
      zones.initializeTimeZones();
      final now = tz.TZDateTime(tz.getLocation('Asia/Kolkata'), 2026, 12, 31, 13);
      expect(dayKey(nextTime(1200, now)), '2026-12-31');
      expect(dayKey(nextTime(480, now)), '2027-01-01');
    });
    test('the next days keep the same time, also over the end of a month', () {
      zones.initializeTimeZones();
      final first = tz.TZDateTime(tz.getLocation('Asia/Kolkata'), 2026, 12, 25, 20, 30);
      final last = dayLater(first, DeviceReminders.daysAhead - 1);
      expect((dayKey(last), last.hour, last.minute), ('2027-01-07', 20, 30));
    });
    test('shows the time of day', () {
      expect(Words.clock(1200), '8:00 pm');
      expect(Words.clock(0), '12:00 am');
      expect(Words.clock(785), '1:05 pm');
    });
  });

  test('a computer plays one tone for each raised line', () {
    const gap = Duration(milliseconds: 220);
    final sound = tones(5, gap: gap, strong: true);
    final samples = sound.buffer.asInt16List(44);
    expect(String.fromCharCodes(sound.sublist(0, 4)), 'RIFF');
    var tonesHeard = 0;
    var quiet = 1000;
    for (final s in samples) {
      if (s.abs() > 3000 && quiet > 500) tonesHeard++;
      quiet = s.abs() > 3000 ? 0 : quiet + 1;
    }
    expect(tonesHeard, 5);
    expect(samples.map((s) => s.abs()).reduce((a, b) => a > b ? a : b), lessThan(20000)); // never too loud
  });
}
