import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../device/device.dart';
import 'frame_picture.dart';

/// Opens the camera on the back of the device. Fails when there is none, or when the user has not allowed it.
Future<CameraController> openCamera(ResolutionPreset size) async {
  final cameras = await availableCameras();
  final back = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cameras.first);
  final camera = CameraController(back, size,
      enableAudio: false,
      imageFormatGroup: defaultTargetPlatform == TargetPlatform.android ? ImageFormatGroup.yuv420 : ImageFormatGroup.bgra8888);
  await camera.initialize();
  return camera;
}

/// A copy of the frame that can be turned upright. Only Android sends its frames lying on their side.
FrameCopy copyOf(CameraImage image, CameraController camera) => FrameCopy.of(image,
    quarters: image.format.group == ImageFormatGroup.bgra8888 ? 0 : camera.description.sensorOrientation ~/ 90);

/// The live picture, filling the screen.
Widget livePicture(CameraController? camera) {
  if (camera == null || !camera.value.isInitialized) return const ColoredBox(color: Colors.black);
  final given = camera.value.previewSize!;
  final size = onComputer ? given : given.flipped; // a phone gives the size lying on its side
  return ClipRect(
    child: FittedBox(fit: BoxFit.cover, child: SizedBox.fromSize(size: size, child: CameraPreview(camera))),
  );
}
