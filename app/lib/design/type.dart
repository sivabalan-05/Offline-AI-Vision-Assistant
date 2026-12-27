import 'package:material_ui/material_ui.dart';

/// Anek Tamil draws Tamil and English as one family, and its letters can be made
/// wider (125) or narrower (75) without being squashed.
TextStyle anek(double size, {double weight = 500, double width = 100, Color? color, double height = 1.25}) => TextStyle(
      fontFamily: 'Anek',
      fontSize: size,
      height: height,
      color: color,
      leadingDistribution: TextLeadingDistribution.even,
      fontVariations: [FontVariation('wght', weight), FontVariation('wdth', width)],
    );

/// One word, as big as its box allows. Short words get wide letters and long
/// words get narrow ones, the way a sign painter fits a name on a bus board.
class FillWord extends StatelessWidget {
  const FillWord(this.word, {super.key, required this.color, this.maxSize = 400, this.weight = 750});

  final String word;
  final Color color;
  final double maxSize;
  final double weight;

  static const _lineHeight = 1.12;
  static const _widths = [125.0, 115.0, 105.0, 95.0, 85.0, 75.0];

  TextStyle _style(double size, double width) =>
      anek(size, weight: weight, width: width, color: color, height: _lineHeight);

  static double _measure(String word, TextStyle style) {
    final painter = TextPainter(text: TextSpan(text: word, style: style), textDirection: TextDirection.ltr, maxLines: 1)
      ..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  TextStyle _fit(BoxConstraints box) {
    final size = (box.maxHeight / _lineHeight).clamp(1.0, maxSize);
    for (final width in _widths) {
      final style = _style(size, width);
      if (_measure(word, style) <= box.maxWidth) return style;
    }
    // Still too long with the narrowest letters: make it smaller.
    final tooWide = _measure(word, _style(size, _widths.last));
    return _style(size * box.maxWidth / tooWide * 0.99, _widths.last);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1, // no empty space around the word when the box may shrink
          child: Text(
            word,
            style: _fit(box),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            // The word already fills its box, so the phone's text size must not grow it again.
            textScaler: TextScaler.noScaling,
          ),
        ),
      );
}
