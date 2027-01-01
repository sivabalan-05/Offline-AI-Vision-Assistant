import 'dart:math';

/// The name on a strip. [sure] is false when a letter was corrected or only the brand was readable: then the app says "maybe".
class Medicine {
  const Medicine(this.brand, this.ingredients, {required this.sure});

  final String brand; // empty when only the ingredients were found
  final List<String> ingredients;
  final bool sure;

  @override
  String toString() => '$brand|${ingredients.join('; ')}|${sure ? 'yes' : 'maybe'}';
}

/// Picks the medicine name out of the texts of a strip. The same rules as ml/ocr/medicine_match.py, where they are explained
/// and tested: a wrong name is worse than no name.
class MedicineMatcher {
  /// The two lists in assets/medicine/, made by ml/ocr/export_medicine.py: a tab stands between the two columns.
  MedicineMatcher(String ingredients, String brands) {
    for (final name in _notMedicines) {
      _ingredients[clean(name)] = '';
      _wordCount[clean(name)] = name.split(' ').length;
    }
    for (final row in _rows(ingredients)) {
      final [main, others] = row.split('\t');
      for (final name in [main, ...others.split('|')]) {
        final key = clean(name);
        if (key.isEmpty) continue;
        _ingredients.putIfAbsent(key, () => main);
        _wordCount[key] = splitWords(name).length;
        // Vitamin B2 / B12, Vitamin C / E: one letter makes another medicine, so these must be exact.
        if (RegExp(r'\d|\b[A-Za-z]\b').hasMatch(name)) _exact[key] = splitWords(name.toLowerCase());
      }
    }
    for (final key in _ingredients.keys.where((k) => !_exact.containsKey(k))) {
      for (final piece in _pieces(key)) {
        (_index[piece] ??= []).add(key);
      }
    }
    for (final row in _rows(brands)) {
      _brands[clean(row.substring(0, row.indexOf('\t')))] = row;
    }
  }

  static const _maxWords = 4; // longest name, counted in words
  static const _minAlone = 6; // a brand without its ingredient needs at least so many letters
  static const _metals = {'Calcium', 'Magnesium'}; // "Atorvastatin Calcium" is atorvastatin, not a calcium tablet
  static const _separators = {
    'and', 'with', 'each', 'contains', 'equivalent', 'to', 'ip', 'bp', 'usp', 'mg', 'mcg', 'g', 'gm', 'ml', 'iu', //
    'tablet', 'tablets', 'capsule', 'capsules',
  }; // never part of an ingredient's name
  static const _forms = ['tablet', 'tablets', 'capsule', 'capsules'];
  static const _notMedicines = [
    'tartrazine', 'quinoline yellow', 'quinoline', 'titanium dioxide', 'titanium', 'ferric oxide', 'magnesium stearate', //
    'calcium stearate', 'zinc stearate', 'lactose', 'ethyl cellulose', 'analgesic', 'biohexol',
  ]; // colours, fillers, other words on strips and a company
  static final _ironOxide = RegExp(r'iron\s+ox\w*|\w*ox\w*\s+of\s+iron', caseSensitive: false); // a colour

  final _ingredients = <String, String>{}; // cleaned spelling -> main name, '' for what is no medicine
  final _wordCount = <String, int>{};
  final _exact = <String, List<String>>{}; // names with a number or a single letter -> their words
  final _index = <String, List<String>>{}; // 3-letter piece -> spellings, to compare only with similar names
  final _brands = <String, String>{}; // cleaned brand -> its row: brand, tab, ingredients;other possible ingredients

  static Iterable<String> _rows(String list) => list.split('\n').where((row) => row.isNotEmpty);
  static Iterable<String> _pieces(String s) => {for (var i = 0; i < s.length - 2; i++) s.substring(i, i + 3)};

  (String, List<Set<String>>) _brand(String row) {
    final tab = row.indexOf('\t');
    return (row.substring(0, tab), [for (final s in row.substring(tab + 1).split(';')) s.split('|').toSet()]);
  }

  /// (ingredient, number of wrong letters) for these words, or null if unsure.
  (String, int)? _ingredient(List<String> given, {required bool oneLine}) {
    final words = [for (final w in given) w.toLowerCase()], span = words.join();
    // "Folic" and "Acid" may stand on two lines, but two pieces of one word may not.
    if (!oneLine && words.length != (_wordCount[span] ?? words.length)) return null;
    final known = _ingredients[span];
    if (known != null) {
      final exact = _exact[span];
      return exact != null && (!oneLine || exact.join(' ') != words.join(' ')) ? null : (known, 0);
    }
    if (_errorsAllowed(span.length) == 0 || words.any(_separators.contains)) return null;
    final shared = <String, int>{};
    for (final piece in _pieces(span)) {
      for (final key in _index[piece] ?? const <String>[]) {
        shared[key] = (shared[key] ?? 0) + 1;
      }
    }
    final near = <String, (int, String)>{}; // ingredient -> (wrong letters, spelling)
    for (final MapEntry(:key, value: count) in shared.entries) {
      final allowed = _errorsAllowed(min(span.length, key.length));
      if (count < 2 || allowed == 0) continue;
      final wrong = distance(span, key, allowed);
      if (wrong > allowed) continue;
      final before = near[_ingredients[key]!];
      if (before == null || _before((wrong, key), before)) near[_ingredients[key]!] = (wrong, key);
    }
    if (near.isEmpty) return null;
    final ranked = near.entries.toList()..sort((a, b) => _before(a.value, b.value) ? -1 : 1);
    if (ranked.length > 1 && ranked[0].value.$1 == ranked[1].value.$1) return null;
    final MapEntry(key: name, value: (wrong, best)) = ranked.first;
    if (!oneLine && words.length != _wordCount[best]) return null;
    // "Peracetam": Piracetam, or the start of a torn Paracetamol? Say nothing.
    for (final key in shared.keys) {
      if (key.length <= span.length || _ingredients[key] == name || key.contains(best)) continue;
      final start = key.substring(0, span.length), end = key.substring(key.length - span.length);
      if (min(distance(span, start, wrong), distance(span, end, wrong)) <= wrong) return null;
    }
    return (name, wrong);
  }

  static bool _before((int, String) a, (int, String) b) => a.$1 != b.$1 ? a.$1 < b.$1 : a.$2.compareTo(b.$2) < 0;

  /// The names in the order on the strip, which words belong to them, and the names read without a wrong letter.
  (List<String>, Set<int>, Set<String>) _findIngredients(
      List<String> words, List<int> lineOf, List<(int, int)> spans, Set<int> brandLines) {
    final used = <int, String>{}, found = <(int, String)>[], exact = <String>{};
    for (final (start, end) in spans) {
      if ([for (var i = start; i < end; i++) i].any(used.containsKey)) continue;
      final hit = _ingredient(words.sublist(start, end), oneLine: lineOf[start] == lineOf[end - 1]);
      if (hit == null) continue;
      var (name, wrong) = hit;
      if (wrong > 0) {
        if (brandLines.contains(lineOf[start])) continue; // "Piozide M" is a brand, not a misread Pimozide
        // Do fewer words fit better? "Paracetamol I P" is Paracetamol, and "m Afloxacin" is Pefloxacin with one wrong
        // letter, but also Ofloxacin after a stray m: then we say nothing.
        final better = <(String, int)>{};
        for (final (a, b) in spans) {
          if (a < start || b > end || b - a >= end - start) continue;
          final inside = _ingredient(words.sublist(a, b), oneLine: true);
          if (inside != null && inside.$2 < wrong) better.add(inside);
        }
        if (better.isNotEmpty && !better.any((x) => x.$1 == name)) name = '';
        for (final (n, w) in better) {
          if (n == name) wrong = min(wrong, w);
        }
      }
      if (wrong == 0) exact.add(name);
      for (var i = start; i < end; i++) {
        used[i] = name;
      }
      if (name.isNotEmpty) found.add((start, name));
    }
    found.sort((a, b) => a.$1 - b.$1);
    // A metal right behind a medicine is only its salt.
    final names = {
      for (final (start, n) in found)
        if (!(_metals.contains(n) && used[start - 1] != null && !_metals.contains(used[start - 1]))) n,
    };
    // A torn strip can show "citalopram" of "Escitalopram": keep only the longer name.
    final whole = [for (final n in names) if (!names.any((o) => o != n && clean(o).endsWith(clean(n)))) n];
    return (whole, used.keys.toSet(), exact);
  }

  /// null when there is no name that we can say. [lines] are all texts of one strip.
  Medicine? find(List<String> lines) {
    final text = _zeroToO(lines.join('\n')).replaceAll(_ironOxide, ' ');
    final split = [for (final line in text.split('\n')) splitWords(line)];
    final words = [for (final line in split) ...line];
    final lineOf = [for (final (i, line) in split.indexed) for (final _ in line) i]; // word number -> line number
    final spans = [
      for (var start = 0; start < words.length; start++)
        for (var n = 1; n <= _maxWords && start + n <= words.length; n++) (start, start + n),
    ];
    int letters((int, int) s) => words.sublist(s.$1, s.$2).fold(0, (sum, w) => sum + w.length);
    final sizes = {for (final s in spans) s: letters(s)};
    // The longest names first, and among equal ones the first on the strip.
    spans.sort((a, b) => sizes[a] != sizes[b] ? sizes[b]! - sizes[a]! : a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    final lineNames = [
      for (final line in split)
        line.map((w) => w.toLowerCase()).where((w) => RegExp(r'^[a-z]+$').hasMatch(w) && !_separators.contains(w)).join(),
    ];
    final brandLines = {for (final (i, name) in lineNames.indexed) if (_brands.containsKey(name)) i};
    final (names, used, exact) = _findIngredients(words, lineOf, spans, brandLines);

    for (final (start, end) in names.isEmpty ? const <(int, int)>[] : spans) {
      final parts = [for (final w in words.sublist(start, end)) w.toLowerCase()], row = _brands[parts.join()];
      final onlyIngredient = [for (var i = start; i < end; i++) i].every(used.contains);
      if (row == null || lineOf[start] != lineOf[end - 1] || onlyIngredient) continue;
      final (brand, sets) = _brand(row);
      if (parts.length > 1 && parts.any((p) => p.length < 3) && parts.join(' ') != splitWords(brand.toLowerCase()).join(' ')) {
        continue; // "Batch No. XP110" is not the brand "Nox P"
      }
      // The list knows at most two ingredients. One of two on the strip means: another brand, or a torn name.
      for (final s in sets) {
        if (names.toSet().containsAll(s) && (s.length > 1 || names.length == 1)) {
          return Medicine(brand, names, sure: exact.union(s).containsAll(names));
        }
      }
    }
    if (names.isNotEmpty) return Medicine('', names, sure: exact.containsAll(names));

    final alone = {
      for (final i in brandLines)
        // "Rablet" is a brand, but alone it is rather a misread "tablet".
        if (lineNames[i].length >= _minAlone && !_forms.any((word) => distance(lineNames[i], word, 1) <= 1)) lineNames[i],
    };
    if (alone.length != 1) return null;
    final (brand, sets) = _brand(_brands[alone.single]!);
    // "Monocef" can be all we read of "Monocef O", which has other ingredients: then we do not name them.
    final all = [...sets, for (final row in _brands.values) if (row.startsWith('$brand ')) ..._brand(row).$2];
    final same = all.every((s) => s.length == sets.first.length && s.containsAll(sets.first));
    return Medicine(brand, same ? (sets.first.toList()..sort()) : const [], sure: false);
  }
}

/// Lower-case letters and digits only, so "P-650" is the same as "p650".
String clean(String s) => s.toLowerCase().replaceAll(_notInNames, '');
final _notInNames = RegExp('[^a-z0-9]');

/// "EldoPer-SP 10" -> Eldo, Per, SP, 10
List<String> splitWords(String text) => [for (final m in _word.allMatches(text)) m[0]!];
final _word = RegExp(r'[A-Z]?[a-z]+|[A-Z]+|\d+');

/// A zero alone, between letters or before three letters is an o: "Monocef-0", "PARACETAM0L", "0floxacin".
String _zeroToO(String text) => text
    .replaceAll(RegExp(r'(?<![\w.,/])0(?![\w.,/])'), 'O')
    .replaceAllMapped(RegExp(r'(?:(?<=[A-Za-z]{2})|(?<![A-Za-z\d.])(?=0[A-Za-z]{3}))0(?=([A-Za-z]))'),
        (m) => m[1] == m[1]!.toUpperCase() ? 'O' : 'o');

/// How many wrong letters we accept in a name of this length.
int _errorsAllowed(int length) => length < 7 ? 0 : length < 10 ? 1 : 2;

/// Letters to change, add or remove to get from a to b. Stops when it is more than [limit].
int distance(String a, String b, int limit) {
  if ((a.length - b.length).abs() > limit) return limit + 1;
  final row = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    var diagonal = row[0];
    row[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final above = row[j];
      row[j] = min(min(above + 1, row[j - 1] + 1), diagonal + (a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1));
      diagonal = above;
    }
    if (row.reduce(min) > limit) return limit + 1;
  }
  return row.last;
}
