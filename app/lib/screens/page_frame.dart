import 'package:material_ui/material_ui.dart';

import '../app_model.dart';
import '../design/buttons.dart';
import '../design/glass.dart';
import '../design/palette.dart';
import '../design/pressable.dart';
import '../design/sea.dart';
import '../design/signs.dart';
import '../device/device.dart';
import '../speech.dart';
import '../words.dart';

/// The shared shape of the quieter screens: a title, content that scrolls, and the buttons under the thumb.
/// [last] is always the way out, at the bottom left, in the same place on every screen.
class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.title,
    required this.children,
    this.action,
    this.last = Words.home,
    this.lastSign = Sign.home,
  });

  final Line title;
  final List<Widget> children;
  final Widget? action;
  final String last;
  final Sign lastSign;

  @override
  Widget build(BuildContext context) => SayOnOpen(
        title,
        child: SeaScreen(
          veil: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: LayoutBuilder(builder: (context, box) {
                final side = ((box.maxWidth - 680) / 2).clamp(16.0, double.infinity);
                return ListView(
                  padding: EdgeInsets.fromLTRB(side, MediaQuery.paddingOf(context).top + 18, side, 20),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 18),
                      child: Spoken([title],
                          title: true,
                          child: Text(title.text, style: letters(40, weight: FontWeight.w700, color: Skin.of(context).ink))),
                    ),
                    ...children,
                  ],
                );
              }),
            ),
            Foot(left: LongButton(last, sign: lastSign, onTap: () => Navigator.of(context).pop()), right: action),
          ]),
        ),
      );
}

/// Without a screen reader, the app says which screen has opened.
class SayOnOpen extends StatefulWidget {
  const SayOnOpen(this.line, {super.key, required this.child});

  final Line line;
  final Widget child;

  @override
  State<SayOnOpen> createState() => _SayOnOpenState();
}

class _SayOnOpenState extends State<SayOnOpen> {
  @override
  void initState() {
    super.initState();
    if (!readerOn) App.read(context).voice.say([widget.line]);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A message or a question: a lens with a sign in it (or the photo that was not clear), and a card with the words.
class CardFrame extends StatelessWidget {
  const CardFrame({super.key, required this.sign, required this.title, required this.text, required this.foot});

  /// null leaves the place free, so that the photo behind can be seen.
  final Sign? sign;
  final Line title;
  final Line text;
  final Widget foot;

  @override
  Widget build(BuildContext context) => TwoParts(
        first: sign == null
            ? const SizedBox.expand()
            : LayoutBuilder(builder: (context, box) {
                final size = (box.biggest.shortestSide - 32).clamp(0.0, 250.0);
                if (size < 60) return const SizedBox.expand();
                return Center(
                  child: ExcludeSemantics(
                    child: Glass(
                      radius: size / 2,
                      child: SizedBox.square(dimension: size, child: Center(child: SignIcon(sign!, size: size * .42))),
                    ),
                  ),
                );
              }),
        second: Glass(
          radius: 52,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 30, 28, 32),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Spoken([title], title: true, child: Text(title.text, style: letters(42, weight: FontWeight.w700, height: 1.1))),
              const SizedBox(height: 12),
              Spoken([text], child: Text(text.text, style: letters(24, weight: FontWeight.w500, height: 1.35))),
            ]),
          ),
        ),
        foot: foot,
      );
}

/// Two parts above the buttons: one over the other on a phone, side by side in a wide window.
class TwoParts extends StatelessWidget {
  const TwoParts({super.key, required this.first, required this.second, required this.foot});

  final Widget first;
  final Widget second;
  final Widget foot;

  /// How much of the height the second part may take on a phone.
  static const _share = .72;

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, box) => isWide(box)
                  ? Row(children: [
                      Expanded(child: first),
                      Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(0, 14, 28, 6), child: second)),
                    ])
                  : Column(children: [
                      Expanded(child: first),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: box.maxHeight * _share),
                        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: second),
                      ),
                    ]),
            ),
          ),
        ),
        foot,
      ]);
}

bool isWide(BoxConstraints box) => box.maxWidth >= 700;

/// A heading or a short help text on the sea.
class PlainText extends StatelessWidget {
  const PlainText(this.text, {super.key, this.size = 22});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 18, 8, 10),
        child: Spoken([Line(text)], child: Text(text, style: letters(size, height: 1.3, color: Skin.of(context).ink))),
      );
}
