/// Writes Tamil words with English letters: for the screen, which is in English, and for devices without a Tamil voice.
///
/// In Tamil one letter stands for two sounds. At the start of a word and when it is doubled it is hard (k, t, p). Between two
/// vowels and after n or m it is soft (g, d, b).
String romanOf(String text) {
  final parts = _split(text), out = StringBuffer();
  for (var i = 0; i < parts.length; i++) {
    final (letter, vowel) = parts[i];
    final before = i > 0 ? parts[i - 1] : _nothing, after = i + 1 < parts.length ? parts[i + 1] : _nothing;
    final afterSame = before == (letter, ''), beforeSame = vowel == '' && after.$1 == letter;
    final afterNasal = before.$2 == '' && _nasals.contains(before.$1);
    final soft = vowel != '' && (afterNasal || (before.$2 ?? '') != '');
    out
      ..write(switch (letter) {
        _k => soft ? 'g' : 'k',
        _s when afterSame => 'ch', // "cch"
        _s => beforeSame ? 'c' : afterNasal ? 'j' : 's',
        _t => soft ? 'd' : 't',
        _th => beforeSame ? 't' : soft ? 'dh' : 'th',
        _p => soft ? 'b' : 'p',
        _rr => beforeSame ? 't' : before == (_n, '') ? 'dr' : 'r', // as in matrum and endru
        _ when vowel == '' && _nasals.contains(letter) => letter == _m ? 'm' : 'n',
        _ => _others[letter] ?? letter,
      })
      ..write(vowel ?? '');
  }
  final roman = '$out'.replaceAll(RegExp('[\u0B80-\u0BFF]'), '');
  return roman.isEmpty ? roman : roman[0].toUpperCase() + roman.substring(1);
}

bool isTamil(String text) => text.contains(RegExp('[\u0B80-\u0BFF]'));

/// Each consonant with the vowel after it: '' for none. A vowel alone has an empty consonant, and other letters have null.
typedef _Part = (String letter, String? vowel);
const _Part _nothing = (' ', null);

List<_Part> _split(String text) {
  final parts = <_Part>[];
  for (final letter in text.split('')) {
    if (_vowels[letter] case final vowel?) {
      parts.add(('', vowel));
    } else if (_signs[letter] case final vowel?) {
      if (parts.isNotEmpty && parts.last.$2 == 'a') parts.last = (parts.last.$1, vowel); // it takes the place of the "a"
    } else {
      parts.add((letter, _hard.contains(letter) || _others.containsKey(letter) ? 'a' : null));
    }
  }
  return parts;
}

const _k = '\u0B95', _s = '\u0B9A', _t = '\u0B9F', _th = '\u0BA4', _p = '\u0BAA', _rr = '\u0BB1', _n = '\u0BA9', _m = '\u0BAE';
const _hard = {_k, _s, _t, _th, _p};
const _nasals = {'\u0B99', '\u0B9E', '\u0BA3', '\u0BA8', _n, _m};
const _others = {
  '\u0B99': 'ng', '\u0B9E': 'nj', '\u0BA3': 'n', '\u0BA8': 'n', _n: 'n', _m: 'm', '\u0BAF': 'y', '\u0BB0': 'r', //
  '\u0BB2': 'l', '\u0BB5': 'v', '\u0BB4': 'zh', '\u0BB3': 'l', _rr: 'r', '\u0B9C': 'j', '\u0BB7': 'sh', '\u0BB8': 's', '\u0BB9': 'h',
};
const _vowels = {
  '\u0B85': 'a', '\u0B86': 'aa', '\u0B87': 'i', '\u0B88': 'ee', '\u0B89': 'u', '\u0B8A': 'oo', //
  '\u0B8E': 'e', '\u0B8F': 'e', '\u0B90': 'ai', '\u0B92': 'o', '\u0B93': 'o', '\u0B94': 'au',
};

/// The signs of the same vowels after a consonant. The first one means "no vowel".
const _signs = {
  '\u0BCD': '', '\u0BBE': 'aa', '\u0BBF': 'i', '\u0BC0': 'ee', '\u0BC1': 'u', '\u0BC2': 'oo', //
  '\u0BC6': 'e', '\u0BC7': 'e', '\u0BC8': 'ai', '\u0BCA': 'o', '\u0BCB': 'o', '\u0BCC': 'au',
};
