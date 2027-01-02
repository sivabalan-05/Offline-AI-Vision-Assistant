import '../speech.dart';
import '../words.dart';
import 'way_finder.dart';

/// How the phone should tap now.
enum Touch { none, alive, near, stop }

/// What to do after one look at the way.
class Alert {
  const Alert({this.touch = Touch.none, this.lines = const []});

  final Touch touch;
  final List<Line> lines; // empty = say nothing
}

/// Decides when to warn. A single picture can be wrong, for example blurred by a step. So the phone taps at once, but it speaks only when
/// the next picture shows an obstacle too, or when the obstacle is very near. The same obstacle is not repeated all the time.
///
/// It never says that the way is free, because nobody can know that from a picture.
class Watcher {
  static const near = 3.0, veryNear = 1.2; // metres
  static const _again = Duration(seconds: 6);
  static const _stopAgain = Duration(seconds: 3);
  static const _blindAfter = Duration(seconds: 4);
  static const _aliveEvery = Duration(seconds: 4);

  int _seen = 0, _missed = 0; // pictures in a row with and without an obstacle
  int? _said; // the distance that was said last, in whole metres; 0 is "stop"
  DateTime _saidAt = DateTime(0), _felt = DateTime(0);
  DateTime? _blindSince;

  Alert step(Sight sight, DateTime now) {
    final metres = sight.metres;
    if (sight.unknown) return _blind(now, sight.dark);
    _blindSince = null;
    if (metres == null || metres >= near) return _nothing(now);

    _seen++;
    _missed = 0;
    _felt = now;
    final stop = metres < veryNear;
    final touch = stop ? Touch.stop : Touch.near;
    if (_seen < 2 && !stop) return Alert(touch: touch);
    final step = stop ? 0 : metres.round();
    final said = _said;
    final nearer = said == null || step < said;
    if (!nearer && now.difference(_saidAt) < (stop ? _stopAgain : _again)) return Alert(touch: touch);
    _said = step;
    _saidAt = now;
    return Alert(touch: touch, lines: [
      if (stop) const Line(Words.stopWalking),
      Line(sight.thing ?? Words.something),
      if (!stop) Line(Words.metres(step)),
    ]);
  }

  Alert _nothing(DateTime now) {
    _seen = 0;
    if (++_missed >= 2) _said = null; // the next obstacle is a new one
    return _alive(now);
  }

  /// A small tap now and then: the app is still looking. Without it, silence could also mean that the app has stopped.
  Alert _alive(DateTime now) {
    if (now.difference(_felt) < _aliveEvery) return const Alert();
    _felt = now;
    return const Alert(touch: Touch.alive);
  }

  Alert _blind(DateTime now, bool dark) {
    _seen = 0;
    final since = _blindSince ??= now;
    if (now.difference(since) < _blindAfter) return const Alert();
    _blindSince = now; // and say it again after the same time
    return Alert(touch: Touch.stop, lines: [const Line(Words.cannotSee), Line(dark ? Words.tooDark : Words.holdUpright)]);
  }
}
