import 'dart:math';

/// Finds known places in the OCR text, although some letters are wrong. The same rules as in ml/ocr/place_match.py:
/// a place must be similar enough, and no other place may be almost as similar. Otherwise we say nothing.
class Place {
  Place(this.english, this.tamil, this.needed, this.spellings);

  final String english, tamil;

  /// How similar the text must be, from 0 to 1.
  final double needed;
  final List<String> spellings; // cleaned
}

const _margin = .05; // so much better than the second best place
const _leastNeeded = .80;
const _shortest = 6; // shorter words must match exactly
const _mostWords = 3;

/// Small letters without spaces and signs. Long and short u count as the same letter, as the OCR mixes them up.
String clean(String text) => text
    .toLowerCase()
    // Two vowel signs that belong together become one, as in the list of places.
    .replaceAll('\u0BC6\u0BBE', '\u0BCA')
    .replaceAll('\u0BC7\u0BBE', '\u0BCB')
    .replaceAll('\u0BC6\u0BD7', '\u0BCC')
    .replaceAll('\u0BC2', '\u0BC1')
    .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]', unicode: true), '');

/// How much two texts have in common, from 0 to 1: finds the longest shared piece, then looks left and right of it.
/// This is `SequenceMatcher.ratio` of Python.
double similarity(String a, String b) => a.isEmpty && b.isEmpty ? 1 : 2 * _shared(a, b) / (a.length + b.length);

int _shared(String a, String b) {
  if (a.isEmpty || b.isEmpty) return 0;
  var longest = 0, inA = 0, inB = 0;
  var above = List.filled(b.length + 1, 0);
  for (var i = 0; i < a.length; i++) {
    final row = List.filled(b.length + 1, 0);
    for (var j = 0; j < b.length; j++) {
      if (a.codeUnitAt(i) != b.codeUnitAt(j)) continue;
      final length = row[j + 1] = above[j] + 1;
      if (length > longest) (longest, inA, inB) = (length, i - length + 1, j - length + 1);
    }
    above = row;
  }
  if (longest == 0) return 0;
  return longest +
      _shared(a.substring(0, inA), b.substring(0, inB)) +
      _shared(a.substring(inA + longest), b.substring(inB + longest));
}

/// Never less than the similarity, but much faster: counts shared letters without looking at their order.
double _atMost(String a, String b) {
  final left = <int, int>{};
  for (final letter in b.codeUnits) {
    left[letter] = (left[letter] ?? 0) + 1;
  }
  var shared = 0;
  for (final letter in a.codeUnits) {
    final count = left[letter] ?? 0;
    if (count > 0) shared++;
    left[letter] = count - 1;
  }
  return 2 * shared / (a.length + b.length);
}

/// The best place for one piece of text, or null if we are not sure.
(double, Place)? bestPlace(String span, List<Place> places) {
  final best = <String, (double, Place)>{};
  for (final place in places) {
    for (final name in place.spellings) {
      if (name == span) return (1, place);
      if (min(name.length, span.length) < _shortest) continue;
      const tooLow = _leastNeeded - _margin;
      if (2 * min(name.length, span.length) / (name.length + span.length) < tooLow || _atMost(name, span) < tooLow) continue;
      final score = similarity(name, span);
      if (score >= (best[place.english]?.$1 ?? 0)) best[place.english] = (score, place);
    }
  }
  final ranked = best.values.toList()..sort((a, b) => b.$1.compareTo(a.$1));
  if (ranked.isEmpty || ranked[0].$1 < ranked[0].$2.needed) return null;
  if (ranked.length > 1 && ranked[0].$1 - ranked[1].$1 < _margin) return null;
  return ranked[0];
}

/// All places in the text, in reading order and each only once.
List<Place> findPlaces(String text, List<Place> places) {
  final words = [for (final word in text.split(RegExp(r'[\s\-\u2013:/|,]+'))) if (clean(word).isNotEmpty) word];
  final hits = <({double score, int letters, int from, int to, Place place})>[];
  for (var from = 0; from < words.length; from++) {
    for (var to = from + 1; to <= min(words.length, from + _mostWords); to++) {
      final span = clean(words.sublist(from, to).join());
      if (bestPlace(span, places) case (final score, final place)) {
        hits.add((score: score, letters: span.length, from: from, to: to, place: place));
      }
    }
  }
  // The best score first, then the longer text. Each word is used only once.
  hits.sort((a, b) => a.score != b.score
      ? b.score.compareTo(a.score)
      : a.letters != b.letters ? b.letters - a.letters : a.from != b.from ? a.from - b.from : a.to - b.to);
  final used = <int>{}, found = <int, Place>{};
  for (final hit in hits) {
    final span = [for (var i = hit.from; i < hit.to; i++) i];
    if (span.any(used.contains)) continue;
    used.addAll(span);
    found[hit.from] = hit.place;
  }
  final names = <String>{};
  return [for (final from in found.keys.toList()..sort()) if (names.add(found[from]!.english)) found[from]!];
}
