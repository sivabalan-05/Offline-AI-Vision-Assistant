import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/palette.dart';
import '../design/pressable.dart';
import '../design/slab.dart';
import '../design/type.dart';
import '../device/voice.dart';
import '../speech.dart';
import '../words.dart';
import 'page_frame.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = App.of(context);
    final dark = Grounds.of(context).dark;
    return PageFrame(title: const Line(Words.settings), children: [
      _Choice(title: Words.voice, options: [
        for (final lang in Lang.values) (lang.label, app.lang == lang, () => app.chooseLang(lang)),
      ]),
      if (app.kind == VoiceKind.none)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: HelpText(Line(Words.noVoice(app.lang!.label)), size: 22, weight: 600),
        ),
      _Choice(title: Words.speed, options: [
        (Words.slower, null, () => app.changeSpeed(-0.1)),
        (Words.faster, null, () => app.changeSpeed(0.1)),
      ]),
      _Choice(title: Words.screen, options: [
        (Words.lightScreen, !dark, () => app.chooseDark(false)),
        (Words.darkScreen, dark, () => app.chooseDark(true)),
      ]),
    ]);
  }
}

/// Choices in rows of two. The one in use has its colours swapped.
class _Choice extends StatelessWidget {
  const _Choice({required this.title, required this.options});

  final String title;
  final List<(String, bool?, VoidCallback)> options;

  @override
  Widget build(BuildContext context) {
    final grounds = Grounds.of(context);
    final ink = grounds.main.ink;

    Widget slab((String, bool?, VoidCallback) option) {
      final (text, chosen, onTap) = option;
      return Expanded(
        child: TextSlab(text,
            size: 28, selected: chosen, ground: chosen == true ? grounds.other : grounds.main, onTap: onTap),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
        child: Spoken([Line(title)], child: Text(title, style: anek(24, weight: 600, color: ink))),
      ),
      Container(height: 3, color: ink),
      for (var i = 0; i < options.length; i += 2) ...[
        const SizedBox(height: 3),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            slab(options[i]),
            Container(width: 3, color: ink),
            slab(options[i + 1]),
          ]),
        ),
        const SizedBox(height: 3),
        Container(height: 3, color: ink),
      ],
    ]);
  }
}
