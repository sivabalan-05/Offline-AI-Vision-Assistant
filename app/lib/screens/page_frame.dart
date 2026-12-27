import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/palette.dart';
import '../design/pressable.dart';
import '../design/slab.dart';
import '../design/type.dart';
import '../device/device.dart';
import '../speech.dart';
import '../words.dart';

/// The shared shape of the quieter screens: a title, content that scrolls, and actions under the thumb.
/// [last] is always the way out, at the very bottom, in the same place on every screen.
class PageFrame extends StatefulWidget {
  const PageFrame({
    super.key,
    required this.title,
    required this.children,
    this.action,
    this.onAction,
    this.last = Words.home,
  });

  final Line title;
  final List<Widget> children;
  final String? action;
  final VoidCallback? onAction;
  final String last;

  @override
  State<PageFrame> createState() => _PageFrameState();
}

class _PageFrameState extends State<PageFrame> {
  @override
  void initState() {
    super.initState();
    // Without a screen reader, the app says which screen has opened.
    if (!readerOn) App.read(context).voice.say([widget.title]);
  }

  @override
  Widget build(BuildContext context) {
    final grounds = Grounds.of(context);
    final g = grounds.main;
    return Scaffold(
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: SafeArea(
            bottom: false,
            child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                child: Spoken([widget.title],
                    title: true,
                    child: Text(widget.title.text, style: anek(46, weight: 750, width: 88, color: g.ink, height: 1.1))),
              ),
              ...widget.children,
            ]),
          ),
        ),
        if (widget.action != null) ...[
          TextSlab(widget.action!, size: 38, ground: grounds.other, onTap: widget.onAction!),
          Container(height: 3, color: g.floor),
        ],
        ColoredBox(
          color: grounds.other.floor,
          child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              child: TextSlab(widget.last, ground: grounds.other, onTap: () => Navigator.of(context).pop()),
            ),
          ),
        ),
      ]),
    );
  }
}

/// A help text in the language of the voice for the ear, and in English for the eye.
class HelpText extends StatelessWidget {
  const HelpText(this.line, {super.key, this.size = 28, this.weight = 500});

  final Line line;
  final double size;
  final double weight;

  @override
  Widget build(BuildContext context) => Spoken([line],
      child: Text(line.text, style: anek(size, weight: weight, color: Grounds.of(context).main.ink, height: 1.35)));
}
