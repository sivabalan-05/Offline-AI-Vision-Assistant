import 'frame_meter.dart';

/// What the user should do now.
enum Aim { searching, tooDark, left, right, up, down, holdStill, ready }

/// Turns frame readings into calm guidance. It takes the photo when several good frames follow each other.
///
/// For money it follows the most detailed part of the picture, for a bus the board that the detector found.
/// The limits below are first guesses, to be tuned on the three phones.
class Aimer {
  Aimer() : offCentre = .28, stillness = .12, goodFramesNeeded = 5;

  /// The detector needs longer for each frame, and a board can be read anywhere in the photo, not only in the middle.
  Aimer.forBoards() : offCentre = .7, stillness = .3, goodFramesNeeded = 2;

  /// For the whole view there is no middle to find, so no directions are given. Only the light and a still hand count.
  Aimer.forScene() : offCentre = 2, stillness = .3, goodFramesNeeded = 5;

  static const darkest = 0.12;
  static const leastDetail = 0.012;
  static const framesToChange = 2;

  final double offCentre, stillness;
  final int goodFramesNeeded;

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
    final moving = before == null || (r.x - before.x).abs() + (r.y - before.y).abs() > stillness;
    return moving ? Aim.searching : Aim.holdStill;
  }
}
