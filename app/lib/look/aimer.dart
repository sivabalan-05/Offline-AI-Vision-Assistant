import 'frame_meter.dart';

/// What the user should do now.
enum Aim { searching, tooDark, left, right, up, down, holdStill, ready }

/// Turns frame readings into calm guidance. It takes the photo when several good frames follow each other.
///
/// It follows the most detailed part of the picture. The YOLO detector will give the real object later;
/// only this class has to change then. The limits below are first guesses, to be tuned on the three phones.
class Aimer {
  static const darkest = 0.12;
  static const leastDetail = 0.012;
  static const offCentre = 0.28;
  static const goodFramesNeeded = 5;
  static const framesToChange = 2;

  int _good = 0;
  int _sameSeen = 0;
  Aim _last = Aim.searching;
  Aim _shown = Aim.searching;
  FrameReading? _previous;

  Aim step(FrameReading r) {
    final seen = _judge(r);
    _previous = r;
    _good = seen == Aim.holdStill ? _good + 1 : 0;
    if (_good >= goodFramesNeeded) return _shown = Aim.ready;

    // Change the message only after two equal frames, so it does not jump about.
    _sameSeen = seen == _last ? _sameSeen + 1 : 1;
    _last = seen;
    if (_sameSeen >= framesToChange) _shown = seen;
    return _shown;
  }

  Aim _judge(FrameReading r) {
    if (r.light < darkest) return Aim.tooDark;
    if (r.detail < leastDetail) return Aim.searching;
    if (r.x.abs() > offCentre || r.y.abs() > offCentre) {
      if (r.x.abs() >= r.y.abs()) return r.x < 0 ? Aim.left : Aim.right;
      return r.y < 0 ? Aim.up : Aim.down;
    }
    final before = _previous;
    final moving = before == null || (r.x - before.x).abs() + (r.y - before.y).abs() > 0.12;
    return moving ? Aim.searching : Aim.holdStill;
  }
}
