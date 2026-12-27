import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/palette.dart';
import '../design/paving.dart';
import '../design/pressable.dart';
import '../design/slab.dart';
import '../design/type.dart';
import '../speech.dart';
import '../words.dart';
import 'page_frame.dart';

/// "Not sure", "Not ready yet", "Camera is off": a field of domes that says stop, then what to do.
class MessageScreen extends StatefulWidget {
  const MessageScreen({super.key, required this.title, required this.help, this.again});

  final String title;
  final Line help;
  final void Function(BuildContext context)? again;

  @override
  State<MessageScreen> createState() => _MessageScreenState();
}

class _MessageScreenState extends State<MessageScreen> {
  @override
  void initState() {
    super.initState();
    final app = App.read(context);
    app.pulse.care();
    app.voice.say([Line(widget.title), widget.help]);
  }

  @override
  Widget build(BuildContext context) {
    final grounds = Grounds.of(context);
    final g = grounds.main;
    return Scaffold(
      body: Column(children: [
        Expanded(flex: 2, child: Paving(tread: Tread.domes, ground: g)),
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Spoken([Line(widget.title)],
                  title: true, child: SizedBox(height: 104, child: FillWord(widget.title, color: g.ink, maxSize: 92))),
              const SizedBox(height: 12),
              HelpText(widget.help),
            ]),
          ),
        ),
        if (widget.again != null)
          SizedBox(
            width: double.infinity,
            child: TextSlab(Words.again, size: 44, ground: grounds.other, onTap: () => widget.again!(context)),
          ),
        if (widget.again != null) Container(height: 3, color: g.floor),
        ColoredBox(
          color: grounds.other.floor,
          child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              child: TextSlab(Words.home, ground: grounds.other, onTap: () => Navigator.of(context).pop()),
            ),
          ),
        ),
      ]),
    );
  }
}
