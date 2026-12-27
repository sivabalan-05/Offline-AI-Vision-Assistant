import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/buttons.dart';
import '../design/glass.dart';
import '../design/palette.dart';
import '../design/signs.dart';
import '../device/voice.dart';
import '../speech.dart';
import '../words.dart';
import 'page_frame.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = App.of(context);
    final dark = Skin.of(context).dark;
    return PageFrame(title: const Line(Words.settings), children: [
      const PlainText(Words.voice),
      _Choices([for (final lang in Lang.values) (lang.label, app.lang == lang, () => app.chooseLang(lang))]),
      if (app.kind == VoiceKind.none) PlainText(Words.noVoice(app.lang!.label)),
      const PlainText(Words.speed),
      _Choices([
        (Words.slower, null, () => app.changeSpeed(-0.1)),
        (Words.faster, null, () => app.changeSpeed(0.1)),
      ]),
      const PlainText(Words.screen),
      _Choices([
        (Words.lightScreen, !dark, () => app.chooseDark(false)),
        (Words.darkScreen, dark, () => app.chooseDark(true)),
      ]),
    ]);
  }
}

/// Choices in rows of two. The one in use is bright and has a tick.
class _Choices extends StatelessWidget {
  const _Choices(this.options);

  final List<(String, bool?, VoidCallback)> options;

  @override
  Widget build(BuildContext context) {
    Widget button((String, bool?, VoidCallback) option) {
      final (text, chosen, onTap) = option;
      return Expanded(
        child: LongButton(text,
            height: 68,
            selected: chosen,
            sign: chosen == true ? Sign.check : null,
            kind: chosen == true ? GlassKind.lit : GlassKind.dim,
            onTap: onTap),
      );
    }

    return Column(children: [
      for (var i = 0; i < options.length; i += 2) ...[
        if (i > 0) const SizedBox(height: 12),
        Row(children: [button(options[i]), const SizedBox(width: 12), button(options[i + 1])]),
      ],
    ]);
  }
}
