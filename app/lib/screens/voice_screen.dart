import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/palette.dart';
import '../design/pressable.dart';
import '../design/slab.dart';
import '../design/type.dart';
import '../device/device.dart';
import '../device/voice.dart';
import '../speech.dart';
import '../words.dart';

/// The first screen ever shown: one corner for each language of the voice. A blind person can find a
/// corner without seeing, and each language says its own corner. On a computer the keys 1 to 4 do the same.
class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key});

  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> {
  late final AppModel _app = App.read(context);

  static const _keys = [
    [LogicalKeyboardKey.digit1, LogicalKeyboardKey.numpad1],
    [LogicalKeyboardKey.digit2, LogicalKeyboardKey.numpad2],
    [LogicalKeyboardKey.digit3, LogicalKeyboardKey.numpad3],
    [LogicalKeyboardKey.digit4, LogicalKeyboardKey.numpad4],
  ];

  @override
  void initState() {
    super.initState();
    if (!readerOn) _ask();
  }

  /// Asks in one language after the other, until the user has chosen.
  Future<void> _ask() async {
    for (final lang in Lang.values) {
      final kind = await _app.voice.use(lang, _app.speed);
      if (!mounted || _app.lang != null) return;
      if (kind != VoiceKind.none) await _app.say(onComputer ? Words.pressKey : Words.touchCorner);
    }
  }

  @override
  Widget build(BuildContext context) {
    final grounds = Grounds.of(context);
    Widget corner(Lang lang) {
      final name = onComputer ? '${lang.index + 1}  ${lang.label}' : lang.label;
      return Expanded(
        child: Slab(
          // Two and two alike, like the fields of a chess board.
          ground: lang == Lang.tamil || lang == Lang.hindi ? grounds.other : grounds.main,
          lines: [Line(lang.label)],
          onTap: () => _app.chooseLang(lang),
          builder: (context, g) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Center(child: SizedBox(height: 96, child: FillWord(name, color: g.ink, maxSize: 64))),
          ),
        ),
      );
    }

    Widget row(List<Lang> two) =>
        Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: two.map(corner).toList()));

    return CallbackShortcuts(
      bindings: {
        for (final lang in Lang.values)
          for (final key in _keys[lang.index]) SingleActivator(key): () => _app.chooseLang(lang),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: Spoken(const [Line(Words.chooseVoice)],
                    title: true,
                    child: Text(Words.chooseVoice, style: anek(34, weight: 700, color: grounds.main.ink, height: 1.1))),
              ),
            ),
            row(const [Lang.tamil, Lang.english]),
            row(const [Lang.malayalam, Lang.hindi]),
          ]),
        ),
      ),
    );
  }
}
