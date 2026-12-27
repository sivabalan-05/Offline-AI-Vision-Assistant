import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/signs.dart';
import '../device/device.dart';
import '../screens/answer_screen.dart';
import '../screens/message_screen.dart';
import '../speech.dart';
import '../words.dart';
import 'aim_view.dart';
import 'aimer.dart';
import 'frame_meter.dart';

/// The live camera. It guides the user by voice and by touch, then takes the photo by itself.
class LookScreen extends StatefulWidget {
  const LookScreen({super.key});

  @override
  State<LookScreen> createState() => _LookScreenState();
}

class _LookScreenState extends State<LookScreen> with WidgetsBindingObserver {
  static const _frameGap = Duration(milliseconds: 120); // about 8 frames a second is enough to guide
  static const _speechGap = Duration(milliseconds: 1500);

  late final AppModel _app = App.read(context);
  CameraController? _camera;
  Aimer _aimer = Aimer();
  Aim _aim = Aim.searching;
  bool _light = false;
  bool _triedLight = false;
  bool _starting = false;
  bool _busy = false;
  DateTime _lastFrame = DateTime(0);
  DateTime _lastSpeech = DateTime(0);
  Aim? _spoken;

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
    try {
      if (!await _app.money.prepare()) {
        _replace(const MessageScreen(title: Words.noModel, help: Line(Words.noModelHelp)));
        return;
      }
      final cameras = await availableCameras();
      final back = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cameras.first);
      final camera = CameraController(back, ResolutionPreset.high,
          enableAudio: false,
          imageFormatGroup:
              defaultTargetPlatform == TargetPlatform.android ? ImageFormatGroup.yuv420 : ImageFormatGroup.bgra8888);
      await camera.initialize();
      if (!mounted) {
        await camera.dispose();
        return;
      }
      _aimer = Aimer();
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
    if (_busy || !mounted || now.difference(_lastFrame) < _frameGap) return;
    _lastFrame = now;
    final aim = _aimer.step(_measure(image));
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
    _app.say(AimView.textFor(aim));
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
    File? photo;
    Uint8List? picture; // shown behind the answer, only from memory
    try {
      if (camera.value.isStreamingImages) await camera.stopImageStream();
      photo = File((await camera.takePicture()).path);
      final value = await _app.money.read(photo);
      picture = photo.readAsBytesSync();
      _replace(value == null ? _notSure(picture) : AnswerScreen(value: value, photo: picture, again: _again));
    } catch (e) {
      debugPrint('Photo not read: $e');
      _replace(_notSure(picture));
    } finally {
      // The photo is private: the file is deleted as soon as it has been read.
      if (photo != null && photo.existsSync()) photo.deleteSync();
    }
  }

  static MessageScreen _notSure(Uint8List? photo) =>
      MessageScreen(title: Words.notSure, help: const Line(Words.notSureHelp), photo: photo, again: _again);

  static void _again(BuildContext context) =>
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const LookScreen()));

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
          aim: _aim,
          preview: _preview(),
          lightOn: _light,
          onTakeNow: _takePhoto,
          onStop: () => Navigator.of(context).pop(),
          onLight: onComputer ? null : () => _setLight(!_light),
        ),
      );
}
