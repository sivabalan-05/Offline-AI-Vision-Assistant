/// The five things the camera can read. The names match `ml/baseline/prompts.py`.
enum Mode {
  currency(ready: true),
  bus(ready: false),
  medicine(ready: false),
  text(ready: false),
  scene(ready: false);

  const Mode({required this.ready});

  /// False until the mode has a real, tested model on the device. The app never makes up an answer.
  final bool ready;
}
