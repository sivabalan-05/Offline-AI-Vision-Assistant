import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/signs.dart';
import '../device/device.dart';
import '../modes.dart';
import '../screens/answer_screen.dart';
import '../screens/bus_screen.dart';
import '../screens/medicine_screen.dart';
import '../screens/message_screen.dart';
import '../screens/scene_screen.dart';
import '../screens/text_screen.dart';
import '../speech.dart';
import '../words.dart';
import 'aim_view.dart';
import 'aimer.dart';
import 'frame_meter.dart';
import 'frame_picture.dart';

/// The live camera. It guides the user by voice and by touch, then takes the photo by itself.
class LookScreen extends StatefulWidget {
  const LookScreen({super.key, this.mode = Mode.currency});

  final Mode mode;

  @override
  State<LookScreen> createState() => _LookScreenState();
}

class _LookScreenState extends State<LookScreen> with WidgetsBindingObserver {
  static const _frameGap = Duration(milliseconds: 120); // about 8 frames a second is enough to guide
  static const _speechGap = Duration(milliseconds: 1500);

  late final AppModel _app = App.read(context);
  CameraController? _camera;
  late Aimer _aimer = _newAimer();
  Aim _aim = Aim.searching;
  bool _light = false;
  bool _triedLight = false;
  bool _starting = false;
  bool _busy = false;
  bool _finding = false; // the detector is looking at a frame
  DateTime _lastFrame = DateTime(0);
  DateTime _lastSpeech = DateTime(0);
  Aim? _spoken;

  bool get _bus => widget.mode == Mode.bus;
  Aimer _newAimer() => switch (widget.mode) { Mode.bus => Aimer.forBoards(), Mode.scene => Aimer.forScene(), _ => Aimer() };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose(); // the voice goes on: it may be saying the answer already
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _camera == null) _open();
    if (state == AppLifecycleState.hidden) _close(); // the app is in the background, or its window is minimised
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
    if (widget.mode == Mode.scene && !_app.scene.ready) unawaited(_app.say(Words.gettingReady));
    try {
      final (ready, missing) = switch (widget.mode) {
        Mode.bus => (await _app.bus.prepare(), Words.noBusModel),
        Mode.medicine => (await _app.medicine.prepare(), Words.noMedicineModel),
        Mode.text => (await _app.signs.prepare(), Words.noTextModel),
        Mode.scene => (await _app.scene.prepare(), Words.noSceneModel),
        Mode.currency => (await _app.money.prepare(), Words.noModel),
      };
      if (!ready) {
        _replace(MessageScreen(title: missing, help: const Line(Words.noModelHelp)));
        return;
      }
      final cameras = await availableCameras();
      final back = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cameras.first);
      final small = widget.mode == Mode.medicine || widget.mode == Mode.text; // small print needs a photo with more points
      final camera = CameraController(back, small ? ResolutionPreset.veryHigh : ResolutionPreset.high,
          enableAudio: false,
          imageFormatGroup:
              defaultTargetPlatform == TargetPlatform.android ? ImageFormatGroup.yuv420 : ImageFormatGroup.bgra8888);
      await camera.initialize();
      if (!mounted) {
        await camera.dispose();
        return;
      }
      _aimer = _newAimer();
      _busy = false;
      setState(() => _camera = camera);
      await camera.startImageStream(_onFrame);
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

  void _onFrame(CameraImage image) {
    final now = DateTime.now();
    if (_busy || _finding || !mounted || now.difference(_lastFrame) < _frameGap) return;
    _lastFrame = now;
    _bus ? _findBoard(image, _measure(image).light) : _follow(_measure(image));
  }

  /// Follows the board that the detector finds. Frames that come meanwhile are left out.
  Future<void> _findBoard(CameraImage image, double light) async {
    _finding = true;
    final camera = _camera!;
    final onSide = image.format.group == ImageFormatGroup.bgra8888 ? 0 : camera.description.sensorOrientation ~/ 90;
    try {
      final board = await _app.bus.find(await compute(framePicture, FrameCopy.of(image, quarters: onSide)));
      if (!mounted || _busy || camera != _camera) return; // stopped meanwhile
      _follow(FrameReading(light: light, detail: board == null ? 0 : 1, x: board?.x ?? 0, y: board?.y ?? 0));
    } catch (e) {
      debugPrint('Frame not searched: $e'); // the user can still take the photo by hand
    } finally {
      _finding = false;
    }
  }

  void _follow(FrameReading reading) {
    final now = DateTime.now();
    final aim = _aimer.step(reading);
    if (aim != _aim) setState(() => _aim = aim);
    if (aim == Aim.ready) {
      _takePhoto();
      return;
    }
    if (aim == Aim.tooDark && !_triedLight && !onComputer) {
      _triedLight = true; // only once, so the user can switch it off again
      _setLight(true);
    }
    _guide(aim, now);
  }

  FrameReading _measure(CameraImage image) {
    final plane = image.planes.first;
    if (image.format.group == ImageFormatGroup.bgra8888) {
      // iPhone and Windows: the picture is upright, with 4 bytes for each point. We look at green.
      final reading = measure(plane.bytes,
          width: image.width, height: image.height, rowBytes: plane.bytesPerRow, step: 4, offset: 1);
      return onComputer ? reading.forMovingNote : reading;
    }
    // Android: one byte of brightness for each point, and the picture lies on its side.
    return measure(plane.bytes, width: image.width, height: image.height, rowBytes: plane.bytesPerRow)
        .turned(_camera!.description.sensorOrientation ~/ 90);
  }

  /// Say a direction when it changes, and repeat it if the user seems stuck.
  void _guide(Aim aim, DateTime now) {
    final quietFor = now.difference(_lastSpeech);
    if (quietFor < _speechGap || (aim == _spoken && quietFor < _speechGap * 3)) return;
    _lastSpeech = now;
    _spoken = aim;
    _app.say(AimView.textFor(aim, widget.mode));
    aim == Aim.tooDark ? _app.pulse.care() : _app.pulse.edge();
  }

  Future<void> _setLight(bool on) async {
    try {
      await _camera?.setFlashMode(on ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _light = on);
    } catch (e) {
      debugPrint('Light not changed: $e'); // this phone has no light
    }
  }

  Future<void> _takePhoto() async {
    final camera = _camera;
    if (camera == null || _busy) return;
    _busy = true;
    setState(() => _aim = Aim.ready);
    unawaited(_app.pulse.go());
    unawaited(_app.say(Words.reading));
    // A weak phone needs some seconds: say so, because a blind user cannot see that the app is still busy.
    final waiting = Timer.periodic(const Duration(seconds: 5), (_) => _app.say(Words.stillReading));
    File? photo;
    Uint8List? picture; // shown behind the answer, only from memory
    try {
      if (camera.value.isStreamingImages) await camera.stopImageStream();
      photo = File((await camera.takePicture()).path);
      picture = photo.readAsBytesSync();
      _replace(await _answer(photo, picture) ?? _notSure(picture));
    } catch (e) {
      debugPrint('Photo not read: $e');
      _replace(_notSure(picture));
    } finally {
      waiting.cancel();
      // The photo is private: the file is deleted as soon as it has been read.
      if (photo != null && photo.existsSync()) photo.deleteSync();
    }
  }

  /// The screen with the answer, or null when the app is not sure.
  Future<Widget?> _answer(File photo, Uint8List picture) async {
    switch (widget.mode) {
      case Mode.bus:
        final answer = await _app.bus.read(photo);
        return answer == null ? null : BusScreen(answer: answer, photo: picture, again: _again);
      case Mode.medicine:
        final answer = await _app.medicine.read(photo);
        return answer == null ? null : MedicineScreen(answer: answer, today: _app.now, photo: picture, again: _again);
      case Mode.text:
        final answer = await _app.signs.read(photo);
        return answer == null ? null : TextScreen(answer: answer, photo: picture, again: _again);
      case Mode.scene:
        final found = await _app.scene.read(photo);
        return found.isEmpty ? null : SceneScreen(found: found, photo: picture, again: _again);
      case Mode.currency:
        final value = await _app.money.read(photo);
        return value == null ? null : AnswerScreen(value: value, photo: picture, again: _again);
    }
  }

  MessageScreen _notSure(Uint8List? photo) {
    final help = switch (widget.mode) {
      Mode.bus => Words.busNotSureHelp,
      Mode.medicine => Words.medicineNotSureHelp,
      Mode.text => Words.textNotSureHelp,
      Mode.scene => Words.sceneNotSureHelp,
      Mode.currency => Words.notSureHelp,
    };
    return MessageScreen(title: Words.notSure, help: Line(help), photo: photo, again: _again);
  }

  void Function(BuildContext) get _again {
    final mode = widget.mode; // this screen is gone when the button is pressed
    return (context) =>
        Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => LookScreen(mode: mode)));
  }

  Widget _preview() {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized) return const ColoredBox(color: Colors.black);
    final given = camera.value.previewSize!;
    final size = onComputer ? given : given.flipped; // a phone gives the size lying on its side
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox.fromSize(size: size, child: CameraPreview(camera)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: AimView(
          mode: widget.mode,
          aim: _aim,
          preview: _preview(),
          lightOn: _light,
          onTakeNow: _takePhoto,
          onStop: () => Navigator.of(context).pop(),
          onLight: onComputer ? null : () => _setLight(!_light),
        ),
      );
}
