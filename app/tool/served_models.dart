import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:vision_assist/read/models.dart';

/// The real models, run by tool/serve_models.py on this computer. For the checks in this folder.
class ServedModels implements Models {
  final _client = HttpClient();

  @override
  Future<bool> load(List<String> names) async => true;

  @override
  Future<(List<double>, List<int>)> run(String name, Float32List input, List<int> shape) async {
    final request = await _client.post('127.0.0.1', 8787, name);
    request.headers.set('shape', jsonEncode(shape));
    request.contentLength = input.lengthInBytes;
    request.add(input.buffer.asUint8List(input.offsetInBytes, input.lengthInBytes));
    final answer = await request.close();
    final bytes = BytesBuilder();
    await answer.forEach(bytes.add);
    final numbers = Float32List.sublistView(Uint8List.fromList(bytes.takeBytes())); // the buffer itself can be longer
    return (numbers, (jsonDecode(answer.headers.value('shape')!) as List).cast<int>());
  }
}
