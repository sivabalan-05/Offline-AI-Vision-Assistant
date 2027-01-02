# Vision Assist app (Phase 4)

Flutter app for Android phones, iPhone and Windows. The screen is in English. The voice speaks Tamil, English,
Malayalam or Hindi. Everything runs on the device, without internet.

## What works in the code
- **Money:** live camera, spoken aiming, automatic photo, rupee-note model (`assets/models/currency_mobilenet.onnx`), "not sure" below 80 %.
- **Tablet times:** daily reminders entered like a "1-0-1" prescription, and "taken" marks.
- **Bus:** the detector looks for the route board in the live picture and guides to it, then the app takes the photo, cuts the boards out, reads
  them (Tamil and English) and says the number and the places. A doubtful number is not said, and it always adds "Ask someone to be sure".
- **Medicine:** the app takes a photo of the strip, reads every line and says the name and the expiry date, or "Maybe ...", "Name not clear",
  "Expiry date not clear". It warns when the medicine has expired. It does not say the strength (500 mg) yet.
- **Read:** reads signs, notices and papers in Tamil and English, the largest letters first. Each row is said in its own language. Words that the
  OCR is not sure of are left out, and then it says "Some words are not clear". The card shows Tamil in English letters.
- **Around me:** names things in front of the camera, such as people, a cow, a car or stairs. It is always a guess (dim glass), and it says so.
- **Walk:** looks ahead while the user walks, taps and says what is in the way and how far, such as "Person, 2 metres" or "Stop walking". It misses steps,
  holes and thin things, so it supports the cane and does not replace it.

## How Bus reads a board (for the viva)
1. `lib/read/bus/board_finder.dart`: YOLO26n finds the boards. Each board is cut out and enlarged.
2. `lib/read/ocr/text_finder.dart`: the first PaddleOCR model marks where text is; we put the smallest turned box around each text.
3. `text_reader.dart`: the second model reads each strip letter by letter and says how sure it is.
4. `bus_texts.dart`: leaves out the bus company with its town, and takes the largest text that looks like a number, only if the OCR is 97 % sure.
5. `place_match.dart`: compares the words with 1,337 known places, so small reading mistakes do not matter.

These are the same steps and limits as in `ml/detect/`. `tool/bus_check_test.dart` runs this code with the real models on the 33 test photos:
the same number as Python on 31 and the same places on 30 (`results/bus_reading_app.csv`).

## How Medicine reads a strip (for the viva)
1. `lib/read/medicine/medicine_reader.dart`: a strip can lie in any direction. The line finder misses upright lines, so it looks twice: at the
   photo and at the photo turned by a quarter. A line with a score below 95 % is read again upside down, and the better reading counts.
2. `medicine_match.dart`: finds the name with two lists, 1,651 ingredients and 179,907 brands. A brand counts only if its ingredient is on
   the strip too. A corrected letter or a brand alone is only a "maybe".
3. `expiry.dart`: a date is said only if it stands after "EXP", or if it is the later of two dates that are a year or more apart. It is never
   the date after "MFG", and the OCR must be 90 % sure.

The rules are the same as in `ml/ocr/`. `test/medicine_test.dart` compares the names on 208 photos with Python. `tool/medicine_check_test.dart` runs
this code with the real models on 48 real strips: the same name on 48 and the same date on 47 (`results/medicine_reading_app.csv`).
The lists come from the Indian Medicine Dataset (MIT, `assets/medicine/LICENSE.txt`); `python ml/ocr/export_medicine.py` writes them.

## How Read works (for the viva)
1. `lib/read/ocr/lines.dart`: finds and reads the lines, as for medicines. A sign hangs upright, so the turned look is only used if nothing was found.
2. `lib/read/text/arrange.dart`: keeps only sure texts (score 92 % for Tamil, 95 % for English). Words side by side become a row, rows under each
   other become a block. The block with the largest letters is said first.
3. `lib/read/text/roman.dart`: Tamil words in English letters, for the screen and for devices without a Tamil voice.
4. `lib/device/voice.dart`: says a Tamil row with the Tamil voice and an English row with the English voice, whatever language the user has chosen.

The rules are the same as in `ml/ocr/read_text.py`. `tool/text_check_test.dart` runs this code with the real models on 52 signs: the rows are as
good as in Python (121 exact, 57 with a letter wrong, 7 wrong; Python 121, 55 and 6), but not always the same ones (`results/text_reading_app.csv`).

**Opening the photo matters:** `Picture.open` uses Flutter's own decoder. With the one of `package:image`, coloured letters were misread more often.

## How Around me works (for the viva)
1. The photo is made smaller (512 points) and goes to our fine-tuned SmolVLM2-256M, which llama.cpp runs on the processor (`lib/read/scene/scene_reader.dart`).
2. The model answers with an English sentence. **The app never says this sentence:** the model makes up brand names and words on signs, and it
   mixes up left and right.
3. `lib/read/scene/things.dart` looks for known things in it (a fixed list of 73). Only these are said. So the answer is the same in all four languages,
   without a translator.
4. The model can miss a person or a car. So the app never says that the way is free, and every answer ends with a warning.

The two model files (279 MB) are not in git: `python ml/train/export_scene.py` makes them, and the builds on GitHub take them from the release `scene-model-1`.
`tool/scene_check_test.dart` runs this code with the real model on 49 photos (`results/scene_app.csv`).

## How Walk works (for the viva)
1. `lib/walk/walk_screen.dart` takes one live picture after the other, as fast as the phone can. No picture is kept.
2. `way_finder.dart`: the depth model says for each point how many metres away it is.
3. `path.dart`: finds the ground as a flat surface. The phone is about 1.3 m above it, which corrects the distances. Then it looks at a path 80 cm wide: what stands
   there between 25 cm and 2 m above the ground is an obstacle, and the nearest one counts.
4. Only if it is nearer than 3 m, YOLO26n looks for its name. Without a name the app says "Something in the way".
5. `watcher.dart`: the phone taps at once and speaks when the next picture agrees. Below 1.2 m it says "Stop walking" at once. The same thing is repeated only after
   some seconds or when it comes nearer. A small tap every few seconds means: I am still looking.
6. The app never says that the way is free. If it cannot recognise the way for 4 seconds, it says so.

The rule is the same as in `ml/walk/path.py`; `test/walk_test.dart` and `ml/tests/test_walk.py` check the same artificial streets. `tool/walk_check_test.dart` runs
this code with the real models on pictures of real walks (`results/walk_summary.md`).
The two models (44 MB) are not in git: `python ml/walk/export_walk.py` makes them, and the builds take them from the release `walk-models-1`.

## The voice (for the viva)
1. Every text on the screen is an English sentence in `lib/words.dart`.
2. `assets/speech/sentences.json` says how each one sounds in Tamil, Malayalam and Hindi. A test checks that none is missing.
3. The app first looks for the **device's own voice**. If the device has none, it plays **our recordings** (Tamil and Malayalam,
   about 235 short clips each). Names such as "Dolo 650" are then read by the English voice.
4. Hindi has no recordings, so it needs a Hindi voice on the device. If there is none, the app says so and speaks English.
5. TalkBack and VoiceOver get the labels in the language of the voice. With a screen reader on, the app does not read titles a second time.

A new sentence needs a line in `words.dart`, a line in `sentences.json`, and new clips from `tool/make_clips.py`.

**Clips:** made with the finished Piper voices `ta_IN-google-medium` and `ml_IN-google-medium`. Those voices come from recordings by Google
(OpenSLR 65 and 63), licence CC BY-SA 4.0, so our clips have the same licence and Google must be named in the report.

## Phone and computer
| | Android, iPhone | Windows |
|---|---|---|
| Buttons | touch, or slide a finger to hear the words | mouse, or Tab, Enter and Escape; the app says where you are |
| First screen | touch a corner | keys 1 to 4 |
| Feeling | vibration | low tones |
| Aiming | move the phone | move the note, so "up" and "down" change places |
| Light | the phone's light | none |
| Tablet reminders | repeat every day | set for 14 days ahead, and again each time the app opens |

## The look in six lines (for the viva)
- Glass over a quiet sea, in Apple's style. One rule everywhere: **bright glass = yes** (ready, chosen, sure), **dim glass = not yet**.
- `shaders/glass.frag` is a small program for the graphics chip. For every point of a piece of glass it works out which point of the sea is
  seen through it: bent at the rim, blurred behind the words, with light on the edge. We draw it ourselves, so it is the same on all devices.
- If that program does not run, the same pieces are drawn as plain frosted panels. Over the camera they are always frosted.
- The home screen has one large lens (Money) and five tiles that never move. Sliding a finger over them reads them out and opens nothing.
- A rupee answer shows one dot for each raised line that RBI prints on the edge of the note, with one push in the hand for each.
- Words on glass have a contrast of at least 7:1 (WCAG "AAA"). `tool/screenshots_test.dart` measures it on the drawn picture.

The letters are those of the device (San Francisco, Roboto, Segoe). The signs are Framework7 Icons (MIT, `assets/icons_LICENSE.txt`); the sea is
computer-made for this app. The first look ("Paving") is in git, commit `6d20ae2`.

## Folders
| Folder | What is in it |
|---|---|
| `lib/words.dart`, `lib/speech.dart` | the English texts, and what the voice says for them |
| `lib/design/` | colours and letters, sea, glass, signs, buttons |
| `lib/device/` | voice, vibration, storage, reminders |
| `shaders/`, `assets/sea/` | the glass program, and the pictures behind it (each also as a small blurred copy) |
| `lib/look/` | camera, `frame_meter.dart` (light, detail, position), `aimer.dart` (left / right / hold still) |
| `lib/read/` | prepares the photo and runs the rupee model; `ocr/` reads texts, `bus/` bus boards, `medicine/` strips, `text/` signs |
| `lib/walk/` | the obstacle alert: `path.dart` (what is in the way), `watcher.dart` (when to warn) |
| `lib/tablets/`, `lib/screens/` | tablet times; the screens |
| `test/` | tests; `tool/screenshots_test.dart` draws every screen |

## Build
`.github/workflows/app.yml` tests the app, draws the screens and builds the Android and Windows apps on GitHub, so the Mac does not have to.

With Flutter installed: `python3 tool/setup_platforms.py` makes the Android, iPhone and Windows folders, then `flutter run`.
A Windows computer also needs Visual Studio with "Desktop development with C++", and NuGet (`winget install Microsoft.NuGet`).

The four small models in `assets/models/` (29 MB) are in git, so that the builds have them; all other models stay out of git.
- Money: `currency_mobilenet.onnx`. After a new training, copy it from `models/`.
- Bus: `bus_board_yolo26n.onnx`, `ocr_find.onnx` and `ocr_read_ta.onnx`. `python ml/detect/export_app.py` puts them there.

Add a new version with `git add -f`. If a model is not in the app, it says "Money reader is missing", "Bus reader is missing" or "Medicine reader is missing".

The rupee-note model was trained on photos from two open sets, both CC BY 4.0, which must be named in the report: "Indian Currency Dataset", Mendeley Data 8ckhkssyn3,
and "Indian Currency Dataset", doi 10.17632/48ympv8jjf.1.
