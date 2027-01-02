import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../app_model.dart';
import '../design/buttons.dart';
import '../design/glass.dart';
import '../design/palette.dart';
import '../design/pressable.dart';
import '../design/sea.dart';
import '../design/signs.dart';
import '../device/device.dart';
import '../look/camera.dart';
import '../look/frame_picture.dart';
import '../screens/message_screen.dart';
import '../speech.dart';
import '../words.dart';
import 'watcher.dart';
import 'way_finder.dart';

/// Looks ahead while the user walks, and warns about things in the way. It looks at one picture after the other, as fast as the
/// phone can. No picture is kept.
class WalkScreen extends StatefulWidget {
  const WalkScreen({super.key});

  @override
  State<WalkScreen> createState() => _WalkScreenState();
}

class _WalkScreenState extends State<WalkScreen> with WidgetsBindingObserver {
  late final AppModel _app = App.read(context);
  final _watcher = Watcher();
  CameraController? _camera;
  bool _starting = false;
  bool _looking = false; // the models are busy with a picture, newer ones are left out
  bool _light = false, _triedLight = false;
  Sight _sight = const Sight();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_keepScreenOn(false));
    _camera?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _camera == null) _open();
    if (state == AppLifecycleState.hidden) _close();
  }

  Future<void> _close() async {
    final camera = _camera;
    if (camera == null) return;
    setState(() {
      _camera = null;
      _light = false;
    });
    await camera.dispose();
  }

  Future<void> _open() async {
    if (_starting) return;
    _starting = true;
    unawaited(_app.say(Words.walkStart));
    try {
      if (!await _app.way.prepare()) {
        _replace(const MessageScreen(title: Words.noWalkModel, help: Line(Words.noModelHelp)));
        return;
      }
      final camera = await openCamera(ResolutionPreset.high);
      if (!mounted) {
        await camera.dispose();
        return;
      }
      setState(() => _camera = camera);
      await _keepScreenOn(true);
      await camera.startImageStream(_look);
    } catch (e) {
      debugPrint('Camera not opened: $e');
      _replace(const MessageScreen(title: Words.noCamera, help: Line(Words.noCameraHelp), sign: Sign.camera));
    } finally {
      _starting = false;
    }
  }

  void _replace(Widget screen) {
    if (mounted) Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => screen));
  }

  /// If the screen went dark by itself, the camera would stop, and with it the warnings.
  Future<void> _keepScreenOn(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      debugPrint('Screen not kept on: $e');
    }
  }

  Future<void> _look(CameraImage image) async {
    final camera = _camera;
    if (_looking || camera == null) return;
    _looking = true;
    Sight sight;
    try {
      sight = await _app.way.look(await compute(framePicture, copyOf(image, camera)), near: Watcher.near);
    } catch (e) {
      debugPrint('Way not seen: $e');
      sight = const Sight(unknown: true); // the user is told when this goes on for some seconds
    } finally {
      _looking = false;
    }
    if (mounted && camera == _camera) _warn(sight);
  }

  void _warn(Sight sight) {
    setState(() => _sight = sight);
    if (sight.dark && !_triedLight && !onComputer) {
      _triedLight = true; // only once, so the user can switch it off again
      unawaited(_setLight(true));
    }
    final alert = _watcher.step(sight, DateTime.now());
    unawaited(switch (alert.touch) {
      Touch.none => null,
      Touch.alive => _app.pulse.edge(),
      Touch.near => _app.pulse.count(2, gap: const Duration(milliseconds: 120)),
      Touch.stop => _app.pulse.count(5, gap: const Duration(milliseconds: 90)),
    });
    if (alert.lines.isNotEmpty) unawaited(_app.voice.say(alert.lines));
  }

  Future<void> _setLight(bool on) async {
    try {
      await _camera?.setFlashMode(on ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _light = on);
    } catch (e) {
      debugPrint('Light not changed: $e'); // this phone has no light
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: WalkView(
          sight: _sight,
          picture: livePicture(_camera),
          lightOn: _light,
          onStop: () => Navigator.of(context).pop(),
          onLight: onComputer ? null : () => _setLight(!_light),
        ),
      );
}

/// The live picture, and one card of glass that says what is in the way.
class WalkView extends StatelessWidget {
  const WalkView({super.key, required this.sight, required this.picture, required this.lightOn, required this.onStop, required this.onLight});

  final Sight sight;
  final Widget picture;
  final bool lightOn;
  final VoidCallback onStop;
  final VoidCallback? onLight; // null on a computer, which has no light

  @override
  Widget build(BuildContext context) {
    final metres = sight.metres;
    final near = metres != null && metres < Watcher.near;
    final stop = near && metres < Watcher.veryNear;
    final word = sight.unknown
        ? Words.cannotSee
        : near
            ? sight.thing ?? Words.something
            : Words.lookingAhead; // never "free": nobody can know that from a picture
    final below = stop ? Words.stopWalking : near ? Words.metres(metres.round()) : null;
    return PhotoScreen(
      photo: picture,
      child: Column(children: [
        const Expanded(child: SizedBox.expand()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Glass(
            kind: near ? GlassKind.lit : GlassKind.dim,
            radius: 44,
            child: Container(
              height: 176,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Spoken(
                [Line(word), if (below != null) Line(below)],
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(child: Shrink(alignment: Alignment.center, child: Text(word, style: letters(44, weight: FontWeight.w700)))),
                  if (below != null)
                    Flexible(
                        child: Shrink(alignment: Alignment.center, child: Text(below, style: letters(56, weight: FontWeight.w700)))),
                ]),
              ),
            ),
          ),
        ),
        Foot(
          left: LongButton(Words.stop, sign: Sign.stop, onTap: onStop),
          right: onLight == null ? null : LongButton(lightOn ? Words.lightOff : Words.lightOn, sign: Sign.light, onTap: onLight!),
        ),
      ]),
    );
  }
}
