/// Picks the expiry date out of the texts on a medicine strip. The same rules as ml/ocr/expiry.py.
///
/// A strip shows two dates: when it was made and when it expires. Saying the wrong one is dangerous, so we say a date only if
///  1. it stands right after "EXP" in the same line, and no later date is on the strip, or
///  2. there is no "EXP" with a date, but two dates that are at least a year apart: then the later one is the expiry date.
///  3. It is never a date that stands after "MFG" (made on): on a blurred strip that can be the only readable one.
///  4. The OCR must be sure at least once where it read that date.
library;

const _sureDate = .9;
const _shortestLife = 12; // months between the two dates; nearer ones are from two strips in one photo, or misread
final _madeOn = RegExp('M[FE][GDC]|PKD|MANUF'); // "MFG" is often read as "MEG"
const _months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
const _year = r'(20[1-4]\d|[1-4]\d)(?!\d)';
final _dayToo = RegExp(r'(?<!\d)(\d\d)([/.\-])(\d\d)\2' '$_year'); // "30/06/2027": the day is not needed
final _numbers = RegExp(r'(?<!\d)(0?[1-9]|1[0-2])\s*(?:[/\-]\s*(?=\d\d(?!\d))|[/.\-\s]\s*(?=20\d\d))' '$_year'); // 06/27, 06.2027
final _words = RegExp('(${_months.join('|')})' r'[A-Z]*[\s.,/\-]*' '$_year'); // JUN.2027, JUNE 27

/// A month on a strip. The medicine is good until its last day.
class Expiry implements Comparable<Expiry> {
  const Expiry(this.year, this.month);

  final int year, month;

  bool isOver(DateTime now) => now.year > year || (now.year == year && now.month > month);

  @override
  int compareTo(Expiry other) => (year * 12 + month) - (other.year * 12 + other.month);
  @override
  bool operator ==(Object other) => other is Expiry && compareTo(other) == 0;
  @override
  int get hashCode => year * 12 + month;
  @override
  String toString() => '$year-${'$month'.padLeft(2, '0')}';
}

/// All dates in a text: first those in numbers, then those with the name of the month.
List<Expiry> datesIn(String text) {
  // In India the day comes first. Only if the second number cannot be a month, it is the American way: 06/30/2027.
  final t = text.toUpperCase().replaceAllMapped(_dayToo, (m) => '${int.parse(m[3]!) <= 12 ? m[3] : m[1]}/${m[4]}');
  int year(String y) => y.length == 4 ? int.parse(y) : 2000 + int.parse(y);
  return [
    for (final m in _numbers.allMatches(t)) Expiry(year(m[2]!), int.parse(m[1]!)),
    for (final m in _words.allMatches(t)) Expiry(year(m[2]!), _months.indexOf(m[1]!) + 1),
  ];
}

/// null when the date is not sure. Each text comes with the score of the OCR.
Expiry? findExpiry(List<(String, double)> texts) {
  final found = <Expiry, double>{}; // date -> best score
  final made = <Expiry>{}, marked = <Expiry>{}; // after MFG, after EXP
  for (final (text, score) in texts) {
    for (final date in datesIn(text)) {
      if (score > (found[date] ?? 0)) found[date] = score;
    }
    final line = text.toUpperCase(), exp = line.indexOf('EXP');
    final before = exp < 0 ? line : line.substring(0, exp);
    if (_madeOn.hasMatch(before)) made.addAll(datesIn(before));
    if (exp >= 0) marked.addAll(datesIn(line.substring(exp + 3)).take(1));
  }
  if (found.isEmpty) return null;
  final inOrder = found.keys.toList()..sort(), last = inOrder.last;
  final clear = marked.isEmpty ? last.compareTo(inOrder.first) >= _shortestLife : marked.length == 1 && marked.single == last;
  return clear && !made.contains(last) && found[last]! >= _sureDate ? last : null;
}
