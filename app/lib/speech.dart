import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter/services.dart';

import 'read/text/roman.dart';
import 'words.dart';

/// The languages of the voice, in the order of the four corners on the first screen.
enum Lang {
  tamil('ta', 'Tamil', ['ta-IN'], clips: true),
  english('en', 'English', ['en-IN', 'en-GB', 'en-US']),
  malayalam('ml', 'Malayalam', ['ml-IN'], clips: true),
  hindi('hi', 'Hindi', ['hi-IN']);

  const Lang(this.code, this.label, this.voices, {this.clips = false});

  final String code;
  final String label;

  /// The device voices to look for, the best one first.
  final List<String> voices;

  /// True when the app has its own recordings, for devices without a voice in this language.
  final bool clips;

  Locale get locale => Locale(code, 'IN');
}

/// One thing to show and to say: a sentence from `Words`, sometimes with a word or a name for its {x}.
class Line {
  const Line(this.sentence, [this.x, this.tamil]) : written = false;

  /// Only a name that the user wrote, such as "Dolo 650".
  const Line.name(String name) : this('{x}', name);

  /// Text from a sign. It is said in the language in which it is written, whatever language the user has chosen.
  Line.written(String text)
      : sentence = '{x}',
        x = romanOf(text),
        tamil = isTamil(text) ? text : null,
        written = true;

  final String sentence;
  final String? x;

  /// How the name for {x} is written in Tamil, for the Tamil voice.
  final String? tamil;
  final bool written;

  /// The English text for the screen.
  String get text => x == null ? sentence : sentence.replaceFirst('{x}', x!);
}

/// What the voice says for each English text of the app.
class Sentences {
  Sentences(this._table);

  final Map<String, dynamic> _table;

  static Future<Sentences> load() async =>
      Sentences(jsonDecode(await rootBundle.loadString('assets/speech/sentences.json')) as Map<String, dynamic>);

  bool has(String english) => _table.containsKey(english);

  /// All lines in one language, for the device voice and for the screen reader.
  String text(List<Line> lines, Lang lang) {
    final said = [
      for (final line in lines)
        line.x == null ? _say(line.sentence, lang) : _say(line.sentence, lang).replaceFirst('{x}', lang == Lang.tamil && line.tamil != null ? line.tamil! : _say(line.x!, lang)),
    ];
    // A full stop between two sentences, so that the voice makes a pause.
    return [
      for (final (i, s) in said.indexed) i < said.length - 1 && !RegExp(r'[.?!\u0964]$').hasMatch(s) ? '$s.' : s,
    ].join(' ');
  }

  /// The same lines as single pieces, for the recordings. In these languages the name comes before the rest.
  List<String> pieces(List<Line> lines) => [
        for (final line in lines) ...[
          if (line.x != null) ..._split(line.x!),
          if (line.sentence != '{x}') ..._split(line.sentence),
        ],
      ];

  String _say(String english, Lang lang) =>
      lang == Lang.english ? _word(english, lang) : _split(english).map((piece) => _word(piece, lang)).join(' ');

  /// A name is not in the table, so it stays as it is.
  String _word(String english, Lang lang) => (_table[english] as Map<String, dynamic>?)?[lang.code] as String? ?? english;

  /// A month and its year are said one after the other: "June 2027" is "June", "2027".
  /// A time is put together from parts: "8:05 pm" is said as "Night", "8 o'clock and", "5 minutes".
  static List<String> _split(String english) {
    final month = RegExp(r'^([A-Z][a-z]+) (20\d\d)$').firstMatch(english);
    if (month != null && Words.months.contains(month[1])) return [month[1]!, month[2]!];
    final time = RegExp(r'^(\d+):(\d\d) (am|pm)$').firstMatch(english);
    if (time == null) return [english];
    final hour = int.parse(time[1]!), minutes = int.parse(time[2]!);
    final part = switch (hour % 12 + (time[3] == 'pm' ? 12 : 0)) {
      >= 4 && < 12 => 'Morning',
      >= 12 && < 16 => 'Noon',
      >= 16 && < 19 => 'Evening',
      _ => 'Night',
    };
    if (minutes == 0) return [part, "$hour o'clock"];
    return [part, "$hour o'clock and", if (minutes % 5 == 0) '$minutes minutes' else ...['$minutes', 'minutes']];
  }
}

/// The file with the recording of a sentence: "Too dark" -> "too_dark.mp3". tool/make_clips.py uses the same rule.
String clipName(String english) {
  final name = english.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_');
  return '${name.replaceAll(RegExp(r'^_|_$'), '')}.mp3';
}
