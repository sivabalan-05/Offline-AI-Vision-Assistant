import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:llamadart/llamadart.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../picture.dart';
import 'things.dart';

/// Names the things in front of the camera, on the device itself, without internet.
abstract class SceneReader {
  /// True when the model is loaded already. The first time takes some seconds.
  bool get ready;

  /// Loads the model. Returns false if it is not inside the app.
  Future<bool> prepare();

  /// Names from [things]. Empty when the app is not sure.
  Future<List<String>> read(File photo);
}

/// Our fine-tuned SmolVLM2-256M. llama.cpp runs it on the processor of the phone.
class OnDeviceSceneReader implements SceneReader {
  OnDeviceSceneReader([this._find = _inTheApp]);

  /// Gives the path of a model file.
  final Future<String> Function(String name) _find;
  LlamaEngine? _engine;

  /// The same question as in the training (ml/baseline/prompts.py). The model was not taught another one.
  static const question = 'Describe what is in front of the camera for a blind person in two short sentences. '
      'Mention any obstacle or danger first, with its direction (left, right or ahead).';

  /// The model looks at 512 x 512 points. Larger photos took 6 times longer and the answers were not better.
  static const _longSide = 512;

  @override
  bool get ready => _engine != null;

  @override
  Future<bool> prepare() async {
    try {
      _engine ??= await LlamaEngine.load(
        LlamaModel(ModelSource.path(await _find('words-1.gguf')), projector: ModelSource.path(await _find('picture-1.gguf'))),
        // 4 threads: budget phones have 4 fast cores, and the slow ones would hold them up.
        params: const ModelParams(
            contextSize: 1024, gpuLayers: 0, preferredBackend: GpuBackend.cpu, numberOfThreads: 4, numberOfThreadsBatch: 4),
      );
      return true;
    } catch (e) {
      debugPrint('Scene model not loaded: $e');
      return false;
    }
  }

  @override
  Future<List<String>> read(File photo) async => thingsIn(await describe(photo));

  /// The sentence of the model. It is never shown or said, see [thingsIn].
  Future<String> describe(File photo) async {
    final engine = _engine!..cancelGeneration(); // the user may have left an earlier question
    final picture = await compute(_png, await Picture.open(await photo.readAsBytes(), most: _longSide));
    final answer = StringBuffer();
    final parts = [LlamaImageContent(bytes: picture), const LlamaTextContent(question)];
    await for (final piece in engine.create(
      [LlamaChatMessage.withContent(role: LlamaChatRole.user, content: parts)],
      params: const GenerationParams(maxTokens: 48, temp: 0, penalty: 1), // always the most likely word, so no surprises
    )) {
      answer.write(piece.choices.first.delta.content ?? '');
    }
    return '$answer'.trim();
  }

  static Uint8List _png(Picture p) =>
      img.encodePng(img.Image.fromBytes(width: p.width, height: p.height, bytes: p.bytes.buffer, numChannels: 3));

  /// llama.cpp needs a real file. On Windows and iPhone the files of the app are real files. On Android they are packed inside
  /// the app, so each one is copied once. The cache folder is not in the phone's backup, which would be too full with it.
  static Future<String> _inTheApp(String name) async {
    final asset = 'assets/scene/$name', program = path.dirname(Platform.resolvedExecutable);
    if (Platform.isWindows) return path.join(program, 'data', 'flutter_assets', asset);
    if (Platform.isIOS) return path.join(program, 'Frameworks', 'App.framework', 'flutter_assets', asset);
    final copy = File(path.join((await getApplicationCacheDirectory()).path, name));
    if (!copy.existsSync()) {
      // First under another name: if the phone stops in the middle, half a file is not taken for a whole one.
      final part = File('${copy.path}.part');
      await part.writeAsBytes(Uint8List.sublistView(await rootBundle.load(asset)), flush: true);
      await part.rename(copy.path);
    }
    return copy.path;
  }
}
