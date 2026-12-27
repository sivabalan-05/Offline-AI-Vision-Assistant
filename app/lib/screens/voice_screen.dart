import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/buttons.dart';
import '../design/palette.dart';
import '../design/pressable.dart';
import '../design/sea.dart';
import '../design/signs.dart';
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
    Widget corner(Lang lang) => Expanded(
          child: GlassButton(
            radius: 44,
            lines: [Line(lang.label)],
            onTap: () => _app.chooseLang(lang),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Shrink(
                  alignment: Alignment.center,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const SignIcon(Sign.voice, size: 46),
                    const SizedBox(height: 14),
                    Text(onComputer ? '${lang.index + 1}  ${lang.label}' : lang.label,
                        style: letters(28, weight: FontWeight.w700)),
                  ]),
                ),
              ),
            ),
          ),
        );

    Widget row(Lang left, Lang right) => Expanded(
          child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [corner(left), const SizedBox(width: 12), corner(right)]),
        );

    return CallbackShortcuts(
      bindings: {
        for (final lang in Lang.values)
          for (final key in _keys[lang.index]) SingleActivator(key): () => _app.chooseLang(lang),
      },
      child: Focus(
        autofocus: true,
        child: SeaScreen(
          child: SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 18, 8, 18),
                child: Spoken(const [Line(Words.chooseVoice)],
                    title: true,
                    child: Text(Words.chooseVoice, style: letters(38, weight: FontWeight.w700, color: Skin.of(context).ink))),
              ),
              row(Lang.tamil, Lang.english),
              const SizedBox(height: 12),
              row(Lang.malayalam, Lang.hindi),
            ]),
          ),
        ),
      ),
    );
  }
}
