# Vision Assist app (Phase 4)

Flutter app for Android phones, iPhone and Windows. The screen is in English. The voice speaks Tamil, English,
Malayalam or Hindi. Everything runs on the device, without internet.

## What works in the code
- **Money:** live camera, spoken aiming, automatic photo, rupee-note model (`assets/models/currency_mobilenet.onnx`), "not sure" below 80 %.
- **Tablet times:** daily reminders entered like a "1-0-1" prescription, and "taken" marks.
- **Bus, Medicine, Read, Around me:** say "Not ready yet". The app never makes up an answer. When a model is ready, change `lib/modes.dart` and `lib/look/look_screen.dart`.

## The voice (for the viva)
1. Every text on the screen is an English sentence in `lib/words.dart`.
2. `assets/speech/sentences.json` says how each one sounds in Tamil, Malayalam and Hindi. A test checks that none is missing.
3. The app first looks for the **device's own voice**. If the device has none, it plays **our recordings** (Tamil and Malayalam,
   115 short clips each). Names such as "Dolo 650" are then read by the English voice.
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

## The look in five lines (for the viva)
- It comes from tactile paving in Indian stations: **bars = go, domes = stop**. The vibration has the same two signs.
- Turmeric yellow and brinjal purple are opposite colours, so the text is easy to see (contrast about 11:1). The dark setting swaps them.
- One font, Anek (open licence, `assets/fonts/OFL.txt`). Short words get wide letters, long words narrow ones.
- The home screen has five words that never move. Sliding a finger over them reads them out and opens nothing.
- A rupee answer has the colour of the note and the raised lines that RBI prints on its edge, with one push in the hand for each line.

## Folders
| Folder | What is in it |
|---|---|
| `lib/words.dart`, `lib/speech.dart` | the English texts, and what the voice says for them |
| `lib/design/` | colours, letters, paving, pressable areas |
| `lib/device/` | voice, vibration, storage, reminders |
| `lib/look/` | camera, `frame_meter.dart` (light, detail, position), `aimer.dart` (left / right / hold still) |
| `lib/read/` | prepares the photo and runs the rupee model |
| `lib/tablets/`, `lib/screens/` | tablet times; the screens |
| `test/` | tests; `tool/screenshots_test.dart` draws every screen |

## Build
`.github/workflows/app.yml` tests the app, draws the screens and builds the Android and Windows apps on GitHub, so the Mac does not have to.

With Flutter installed: `python3 tool/setup_platforms.py` makes the Android, iPhone and Windows folders, then `flutter run`.
A Windows computer also needs Visual Studio with "Desktop development with C++", and NuGet (`winget install Microsoft.NuGet`).

The model file is not in git. Copy it from `models/currency_mobilenet.onnx` to `assets/models/`. Without it the app says "Money reader is missing".
