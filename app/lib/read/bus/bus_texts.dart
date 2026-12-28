import 'dart:math';

import 'place_match.dart';

/// Which of the texts on a bus may be said. The same rules as in ml/detect/read_board.py.
const sureText = .7; // texts that the OCR is less sure of are dropped
const _sureNumber = .97; // a wrong bus number is worse than none, so a number needs more
const _companyLike = .8; // the OCR gets some letters wrong

class BusText {
  const BusText(this.text, {this.height = 0, this.box = const Rectangle(0, 0, 0, 0), this.score = 1});

  final String text;
  final double height; // of the letters, in pixels
  final Rectangle<double> box;
  final double score; // how sure the OCR is, 0 to 1
}

/// Names of bus companies, and of other kinds of buses that look almost the same. From assets/bus/bus.json.
class CompanyNames {
  const CompanyNames(this.names, this.short, this.others);

  final List<String> names, short, others;

  bool isIn(String text) {
    final large = text.toUpperCase();
    if (short.any(large.contains)) return true;
    final letters = clean(text);
    final like = names.map((name) => _likeness(name, letters)).reduce(max);
    return like >= _companyLike && like > others.map((name) => _likeness(name, letters)).reduce(max);
  }

  /// How much the most similar piece of the text looks like the name.
  static double _likeness(String name, String text) => [
        for (var i = 0; i < max(1, text.length - name.length + 1); i++)
          similarity(name, text.substring(i, min(text.length, i + name.length))),
      ].reduce(max);
}

/// Leaves out the company name and the words right beside it: the town there is the head office, not where
/// the bus goes. A neighbour with a digit stays, it may be the route number.
List<BusText> withoutCompany(List<BusText> texts, CompanyNames companies) {
  final company = {for (final (i, item) in texts.indexed) if (companies.isIn(item.text)) i};
  final todo = company.toList();
  while (todo.isNotEmpty) {
    final near = texts[todo.removeLast()];
    for (final (i, item) in texts.indexed) {
      final gap = max(item.box.left - near.box.right, near.box.left - item.box.right);
      final level = (item.box.top + item.box.bottom - near.box.top - near.box.bottom).abs() / 2;
      if (gap >= 2 * near.height || level >= near.height / 2 || item.text.contains(RegExp(r'\d'))) continue;
      if (company.add(i)) todo.add(i);
    }
  }
  return [for (final (i, item) in texts.indexed) if (!company.contains(i)) item];
}

final _plate = RegExp(r'\b[A-Z]{2}[\s.\-]*\d{1,2}\b[\s.\-]*(?:[A-Z]{1,3}[\s.\-]*)?(?:\d{4}\b)?'); // TN 21 N 1082
// 157, 21G, T60, but not 3.33 and not a part of a word in any script
final _route = RegExp(r'(?<![\p{L}\p{N}_.:])[A-Z]?\d{1,3}[A-Z]{0,2}(?![\p{L}\p{N}_.:]|\s*\d)', unicode: true);

/// The largest text that looks like a route number, or null if there is none or the OCR is not sure enough of it.
String? routeNumber(List<BusText> texts) {
  BusText? largest;
  String? number;
  for (final item in texts) {
    final found = _route.firstMatch(item.text.toUpperCase().replaceAll(_plate, ' '));
    if (found == null || (largest != null && item.height <= largest.height)) continue;
    largest = item;
    number = found[0];
  }
  return largest != null && largest.score >= _sureNumber ? number : null;
}
