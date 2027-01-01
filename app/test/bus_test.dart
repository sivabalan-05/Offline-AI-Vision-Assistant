import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:vision_assist/look/aimer.dart';
import 'package:vision_assist/look/frame_meter.dart';
import 'package:vision_assist/look/frame_picture.dart';
import 'package:vision_assist/read/bus/board_finder.dart';
import 'package:vision_assist/read/bus/bus_reader.dart';
import 'package:vision_assist/read/bus/bus_texts.dart';
import 'package:vision_assist/read/bus/place_match.dart';
import 'package:vision_assist/read/ocr/text_finder.dart';
import 'package:vision_assist/read/ocr/text_reader.dart';
import 'package:vision_assist/read/picture.dart';

final lists = BusLists(jsonDecode(File('assets/bus/bus.json').readAsStringSync()) as Map<String, dynamic>);

List<String> places(String text) => [for (final p in findPlaces(text, lists.places)) p.english];

/// The answer of the board model for some candidates: centre x, centre y, width, height, score in the square of 640.
Float32List answerFor(List<List<double>> candidates) =>
    Float32List.fromList([for (var row = 0; row < 5; row++) for (final c in candidates) c[row]]);

void main() {
  // The same cases as in ml/tests/test_bus_boards.py, so that both do the same.
  group('boards', () {
    test('come back in pixels of the photo, best first, and each only once', () {
      final input = BoardInput(Picture(200, 100));
      final boards = input.boards(answerFor([[130, 305, 128, 32, .5], [128, 304, 128, 32, .6], [510, 230, 380, 60, .9], [15, 210, 30, 20, .1]]));
      expect(boards.length, 2);
      final [first, second] = boards;
      for (final (found, wanted) in [(first.left, 100), (first.top, 12.5), (first.right, 200), (first.bottom, 31.25),
          (second.left, 20), (second.top, 40), (second.right, 60), (second.bottom, 50)]) {
        expect(found, closeTo(wanted, .01));
      }
      expect(input.boards(answerFor([])), isEmpty);
    });

    test('are cut out with a margin, enlarged, and never outside the photo', () {
      final photo = Picture(200, 100);
      expect(cutOut(photo, const Board(20, 40, 60, 50, 1)).width, 640);
      final all = cutOut(photo, const Board(0, 0, 200, 100, 1));
      expect((all.width, all.height), (640, 320));
    });
  });

  test('a picture keeps its colours when its size changes', () {
    final photo = Picture(40, 40);
    for (var i = 0; i < photo.bytes.length; i++) {
      photo.bytes[i] = [200, 100, 50][i % 3];
    }
    for (final small in [photo.resize(13, 7), photo.resize(100, 90, cubic: true)]) {
      expect(small.bytes.take(3), [200, 100, 50]);
      expect(small.bytes.skip(small.bytes.length - 3), [200, 100, 50]);
    }
  });

  testWidgets('a photo file is opened upright', (tester) async {
    // Lying on its side, as phones save it: the left half is red, the note "turn a quarter to the right" stands in the file.
    final lying = img.Image(width: 64, height: 32);
    img.fill(lying, color: img.ColorRgb8(0, 0, 255));
    img.fillRect(lying, x1: 0, y1: 0, x2: 31, y2: 31, color: img.ColorRgb8(255, 0, 0));
    lying.exif.imageIfd.orientation = 6;
    final picture = (await tester.runAsync(() => Picture.open(img.encodeJpg(lying, quality: 100))))!;
    expect((picture.width, picture.height), (32, 64));
    final top = (8 * 32 + 16) * 3, bottom = (56 * 32 + 16) * 3;
    expect([picture.bytes[top] > 200, picture.bytes[top + 2] < 50], [true, true], reason: 'red is on top');
    expect([picture.bytes[bottom] < 50, picture.bytes[bottom + 2] > 200], [true, true], reason: 'blue is below');
  });

  test('a turned text is cut out straight', () {
    final picture = Picture(40, 40); // black, with a white field from (10, 5) to (20, 25)
    for (var y = 5; y < 25; y++) {
      picture.bytes.fillRange((y * 40 + 10) * 3, (y * 40 + 20) * 3, 255);
    }
    // The text reads downwards: its top left corner is at the top right.
    final cut = picture.straighten(const [Dot(20, 5), Dot(20, 25), Dot(10, 25), Dot(10, 5)], 20, 10);
    expect((cut.width, cut.height), (20, 10));
    expect(cut.bytes[(5 * 20 + 10) * 3], 255);
    expect([for (var x = 0; x < 20; x++) cut.bytes[(5 * 20 + x) * 3]], everyElement(255));
  });

  test('a turned line of text is found with its four corners', () {
    // A bar of 100 x 10 points, turned by about 11 degrees, in a map of 160 x 96.
    final map = List.filled(160 * 96, 0.0);
    for (var y = 0; y < 96; y++) {
      for (var x = 0; x < 160; x++) {
        final u = (x - 80) * .98 + (y - 48) * .199, v = -(x - 80) * .199 + (y - 48) * .98;
        if (u.abs() <= 50 && v.abs() <= 5) map[y * 160 + x] = .9;
      }
    }
    final [box] = textBoxes(map, 160, 96, Picture(320, 192));
    final [topLeft, topRight, bottomRight, bottomLeft] = box;
    expect(topLeft.x < topRight.x && bottomLeft.x < bottomRight.x && topLeft.y < bottomLeft.y, isTrue);
    expect(atan2(topRight.y - topLeft.y, topRight.x - topLeft.x), closeTo(.2, .03));
    expect(topLeft.distanceTo(topRight), closeTo(230, 10)); // twice as large as in the map, and a little more
    expect(textBoxes(List.filled(160 * 96, .2), 160, 96, Picture(320, 192)), isEmpty);
  });

  test('letters are put together: doubles and gaps are left out', () {
    // Steps: gap, B, B, gap, B, space
    List<double> step(int k) => [for (var i = 0; i < 4; i++) i == k ? .9 : .02];
    final (text, score) = textFrom([0, 2, 2, 0, 2, 3].expand(step).toList(), 4, ['A', 'B']);
    expect(text, 'BB ');
    expect(score, closeTo(.9, 1e-9));
  });

  group('the route number', () {
    String? number(List<(String, double)> texts, {double score = 1}) =>
        routeNumber([for (final (text, height) in texts) BusText(text, height: height, score: score)]);

    test('is the largest text that looks like one', () {
      expect(number([('EXP', 60), ('157', 60), ('21', 12)]), '157');
      expect(number([('T60 \u0BA4\u0BBE\u0BAE\u0BCD', 50)]), 'T60');
      expect(number([('588b', 30)]), '588B');
    });
    test('is no number plate, phone number or time', () {
      expect(number([('TN 21 N 1082', 30), ('94450 30516', 30), ('KL.15', 30), ('4330', 30), ('3.33', 40), ('10:45', 40)]), null);
      expect(number([]), null);
    });
    test('is not said when the OCR is in doubt, and no smaller number instead of it', () {
      expect(number([('85', 60)], score: .96), null);
      expect(routeNumber(const [BusText('391', height: 60, score: .8), BusText('7', height: 10)]), null);
    });
  });

  test('similarity is the same as in Python', () {
    expect(similarity('nellore', 'vellore'), closeTo(.857142, 1e-5));
    expect(similarity('abxcd', 'abcd'), closeTo(.888888, 1e-5));
    expect(similarity('', 'a'), 0);
  });

  test('places are found although letters are wrong, and never guessed', () {
    expect(places('KANCHIPURAN 620K'), ['Kanchipuram']);
    expect(places('T. Nagar'), ['T. Nagar']);
    expect(places('CHENNAI - VELLORE / CHENNAI'), ['Chennai', 'Vellore']); // each only once
    expect(places('ULTRA DELUXE AIR BUS'), isEmpty);
    // A Tamil vowel that the OCR writes as two signs instead of one.
    expect(clean('\u0B95\u0BC6\u0BBE'), clean('\u0B95\u0BCA'));
  });

  test('the town beside the company name is not where the bus goes', () {
    BusText line(String text, double left, double top) => BusText(text, height: 20, box: Rectangle(left, top, 100, 20));
    for (final name in lists.companies.names) {
      expect(lists.companies.isIn(name), isTrue);
    }
    for (final name in lists.companies.others) {
      expect(lists.companies.isIn(name), isFalse, reason: 'only a kind of bus, such as an express bus');
    }
    final kept = withoutCompany(
        [line('TNSTC', 0, 0), line('MADURAI', 110, 2), line('157', 220, 0), line('CHENNAI', 600, 0), line('SALEM', 0, 60)],
        lists.companies);
    expect([for (final t in kept) t.text], ['157', 'CHENNAI', 'SALEM']);
  });

  group('a camera frame becomes an upright picture', () {
    test('from an iPhone or a computer', () {
      final bytes = Uint8List(8 * 4 * 4);
      bytes.setAll(0, [10, 20, 30]); // blue, green, red
      final picture = framePicture(FrameCopy(width: 8, height: 4, planes: [bytes], rowBytes: [32], stepBytes: [4]));
      expect((picture.width, picture.height), (4, 2));
      expect(picture.bytes.take(3), [30, 20, 10]);
    });

    test('from Android, which sends it lying on its side', () {
      final light = Uint8List(8 * 4)..fillRange(0, 32, 50);
      light[0] = 200; // top left of the lying frame is top right of the upright picture
      final grey = Uint8List(4 * 2)..fillRange(0, 8, 128);
      final picture = framePicture(FrameCopy(
          width: 8, height: 4, planes: [light, grey, grey], rowBytes: [8, 4, 4], stepBytes: [1, 1, 1], quarters: 1));
      expect((picture.width, picture.height), (2, 4));
      expect(picture.bytes.sublist(0, 6), [50, 50, 50, 200, 200, 200]);
    });
  });

  test('aiming at a bus: a board near the edge gives a direction, two good frames take the photo', () {
    FrameReading board(double x) => FrameReading(light: .5, detail: 1, x: x, y: -.4);
    final aimer = Aimer.forBoards()..step(board(.9));
    expect(aimer.step(board(.9)), Aim.right);
    aimer.step(board(.2)); // it has moved a lot, so wait
    aimer.step(board(.1));
    expect(aimer.step(board(.1)), Aim.ready);
    expect((Aimer.forBoards()..step(const FrameReading(light: .5, detail: 0, x: 0, y: 0))).step(
        const FrameReading(light: .5, detail: 0, x: 0, y: 0)), Aim.searching);
  });
}
