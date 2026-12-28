import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../picture.dart';
import 'board_finder.dart';
import 'bus_texts.dart';
import 'place_match.dart';
import 'text_finder.dart';
import 'text_reader.dart';

/// What stands on the boards of a bus. The number is null when we are not sure of it.
class BusAnswer {
  const BusAnswer(this.number, this.places);

  final String? number;
  final List<Place> places;
}

/// Reads the route board of a bus on the device itself, without internet.
abstract class BusReader {
  /// Loads the models. Returns false if one is not inside the app.
  Future<bool> prepare();

  /// Where the best board is in a camera picture: -1 is the left / top edge, 0 the middle, 1 the right / bottom edge.
  /// null when there is no board.
  Future<Point<double>?> find(Picture frame);

  /// null when nothing could be read for sure.
  Future<BusAnswer?> read(File photo);
}

/// Letters, places and company names, made by ml/detect/export_app.py.
class BusLists {
  BusLists(Map<String, dynamic> json)
      : letters = _texts(json['letters']),
        companies = CompanyNames(_texts(json['company']), _texts(json['company_short']), _texts(json['other_buses'])),
        places = [
          for (final p in json['places'] as List)
            Place(p['english'] as String, p['tamil'] as String, (p['needed'] as num).toDouble(), _texts(p['spellings'])),
        ];

  final List<String> letters;
  final CompanyNames companies;
  final List<Place> places;

  static List<String> _texts(dynamic list) => (list as List).cast<String>();
}

class OnDeviceBusReader implements BusReader {
  OnDeviceBusReader(this._models, [this._lists]);

  final Models _models;
  BusLists? _lists;

  @override
  Future<bool> prepare() async {
    _lists ??= BusLists(jsonDecode(await rootBundle.loadString('assets/bus/bus.json')) as Map<String, dynamic>);
    return _models.load([boardModel, textFinderModel, textReaderModel]);
  }

  @override
  Future<Point<double>?> find(Picture frame) async {
    final boards = await _boards(frame);
    if (boards.isEmpty) return null;
    final best = boards.first;
    return Point((best.left + best.right) / frame.width - 1, (best.top + best.bottom) / frame.height - 1);
  }

  @override
  Future<BusAnswer?> read(File photo) async {
    final picture = await compute(Picture.open, await photo.readAsBytes());
    final texts = <BusText>[];
    for (final board in await _boards(picture)) {
      final piece = await compute(_cut, (picture, board));
      texts.addAll(withoutCompany(await _texts(piece), _lists!.companies));
    }
    final places = _lists!.places, all = texts.map((t) => t.text).join(' ');
    final found = await compute(_named, (all, places));
    final number = routeNumber(texts);
    return number == null && found.isEmpty ? null : BusAnswer(number, found);
  }

  // The slow steps, as functions that can run off the main thread.
  static Picture _cut((Picture, Board) x) => cutOut(x.$1, x.$2);
  static List<Place> _named((String, List<Place>) x) => findPlaces(x.$1, x.$2);
  static List<List<Dot>> _boxes((List<double>, List<int>, Picture) x) => textBoxes(x.$1, x.$2[3], x.$2[2], x.$3);

  Future<List<Board>> _boards(Picture picture) async {
    final input = await compute(BoardInput.new, picture); // off the main thread, so speech stays smooth
    final (answer, _) = await _models.run(boardModel, input.values, BoardInput.shape);
    return input.boards(answer);
  }

  Future<List<BusText>> _texts(Picture piece) async {
    final (input, shape) = await compute(textFinderInput, piece);
    final (map, _) = await _models.run(textFinderModel, input, shape);
    final texts = <BusText>[];
    for (final box in await compute(_boxes, (map, shape, piece))) {
      final (strip, size) = textReaderInput(piece, box);
      final (answer, [_, _, kinds]) = await _models.run(textReaderModel, strip, size);
      final (text, score) = textFrom(answer, kinds, _lists!.letters);
      if (score < sureText) continue;
      final xs = box.map((p) => p.x), ys = box.map((p) => p.y);
      final (left, top) = (xs.reduce(min), ys.reduce(min));
      texts.add(BusText(text,
          height: box[0].distanceTo(box[3]),
          box: Rectangle(left, top, xs.reduce(max) - left, ys.reduce(max) - top),
          score: score));
    }
    return texts;
  }
}
