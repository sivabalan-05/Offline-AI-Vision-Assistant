# Project Plan

**Split of work:** Claude writes the code, scripts, notebooks and documents. Sivabalan runs things that need
real hardware (Mac GPU, Kaggle, phones, camera), takes photos, tests, and learns the code for the viva.

Status key: ✅ done · 🔄 in progress · ⬜ not started

## Phase 1 — Setup and baseline (Weeks 1–2) ✅

| # | Task | Who | Status |
|---|---|---|---|
| 1.1 | Project folder, README, plan, setup guide | Claude | ✅ |
| 1.2 | Baseline scripts: labels, run model, score (transformers + MLX + dummy) | Claude | ✅ |
| 1.3 | Pipeline self-test with a dummy model | Claude | ✅ |
| 1.4 | Data collection guide + labels template | Claude | ✅ |
| 1.5 | GitHub repo `sivabalan-05/Offline-AI-Vision-Assistant` | Sivabalan created → Claude pushed | ✅ |
| 1.6 | Install Python packages on Mac, run self-test (conda env `vision-assist`, Python 3.11) | Claude | ✅ |
| 1.7 | 30 test photos, fill labels.csv (from Wikimedia Commons, open licences; list in `data/test_set/sources.csv`). | Claude | ✅ |
| 1.8 | Run base models (256M, 500M, base paper) and score → `results/baseline_summary.md` | Claude | ✅ |
| 1.9 | Analyse failures, decide model size and dataset focus → `results/baseline_analysis.md` | Claude | ✅ |
| 1.10 | Add own iPhone photos (imperfect, like a blind user) to the test set. Got 10 real medicine strips; 10 more Commons photos (currency 3, bus 2, text 3, scene 2) stand in for the rest → 50 photos. No more own photos are needed; any later gaps are filled from the web or generated | Sivabalan + Claude | ✅ |

**Output of Phase 1:** a "before fine-tuning" accuracy and latency table, used in the report.
Result: all base models 18–24 % on 50 photos (23–33 % on the first 30); none reads Tamil or bus route numbers (see `results/baseline_analysis.md`).

## Phase 2 — Dataset (Weeks 3–6) 🔄
- Priority order (from baseline): Tamil text → bus route boards → medicine strips (incl. no visible expiry) → rupee notes → scenes.
- ✅ Test offline Tamil OCR (PaddleOCR Tamil, Tesseract `tam`) on the Tamil test photos → `results/ocr_tamil_analysis.md`. PaddleOCR mobile wins (4/7 exact, 5/7 near; Tesseract 1/7).
- ✅ Place-name list: `data/place_names.csv` (91 rows: TN/Puducherry towns, Chennai + Puducherry bus stops, stop words; Tamil + English + spellings).
- ✅ Synthetic images (no more real videos available): `ml/data/make_synthetic.py` → 300 bus boards (LED / painted / printed) + 300 Tamil/English signs on real lab backgrounds, with blur, low light, tilt, glare, finger. Labels exact. All 24 test-set keywords (routes, place names) held out — checked, 0 leaks.
- ✅ PaddleOCR check of the 600 synthetic images: Tamil name near-correct on 90 % of bus boards and 99 % of signs, route number 93 %; LED boards hardest (80 %) → `results/place_match_analysis.md`.
- ✅ Place-name correction: `ml/ocr/place_match.py` (test: `ml/tests/test_place_match.py`). Score >= 0.85 = sure, 0.80–0.85 = "maybe, please verify". Real test photos: 4/7 → 6/7 Tamil keywords, counting "maybe" (still 4/7 with sure only).
- ✅ Look-alike towns (26 Dec): a missing town was announced as another one (Nellore as Vellore). Second list `data/town_names.csv` (1,246 towns, `ml/data/make_town_names.py`), near misses there are only a "maybe" → `results/place_match_analysis.md`, part 4.
- ✅ Frame extractor for phone videos: `ml/data/extract_frames.py` (videos in `data/raw/videos/<mode>/` → sharp, non-duplicate frames in `data/train_pool/` + `frames.csv`; split train/val by video; max 20 frames/video, spread evenly; `data/train_pool/video_trims.csv` cuts unwanted parts, e.g. faces).
- First video in: `scene/IMG_9754.MOV` (computer lab) → 20 frames (face close-ups after 23 s cut).
- ✅ Frames cleaned (`ml/data/clean_frames.py`: 12 with faces blurred, 4 with an email screen dropped) and the 16 left are labelled (written and checked by AI, not by a person). Synthetic images re-made with the clean backgrounds.
- ✅ Real Tamil word test: 1901 photos, 43 % exact, 65 % near (`ml/ocr/real_words_test.py`). Much lower than on synthetic images; next idea: fine-tune the Tamil recogniser.
- Collection guidelines per category; augmentation (blur, low light, tilt, crop, finger occlusion).
- ✅ Public data samples (all CC BY 4.0) in our CSV format: `ml/data/fetch_public.py` → `data/public/` (315 rupee note photos, 45 for each of 7 values; 1901 real Tamil words, 300 VizWiz photos taken by blind people, 54 of them "not clear").
- Auto-label photos with a cloud vision model → Sivabalan verifies and corrects.
- ✅ Train / validation split, no overlap with the test photos: `ml/data/make_split.py` → `data/splits/train.csv` (2956 rows: 1263 VLM, 1693 OCR) and `val.csv` (454: 246 VLM, 208 OCR). Run again when data is added.
- ✅ Medicine strips, synthetic: `ml/data/make_medicine.py` → 300 images, mostly invented brand names. If OCR cannot read a field, its answer is "not visible" (expiry not visible in 104 of 300). Real strips: 10 photos, test only (none for training). Medicines in them (metformin, pantoprazole, folic acid) were replaced in the synthetic strips; `make_split.py` now checks this.
- ✅ Decided: VLM answers are English only (done in `make_split.py`). Tamil-only boards: "Destination: not visible"; Tamil-only signs: "Tamil text". PaddleOCR reads the Tamil. 22 synthetic boards that OCR could not read are left out of the VLM data.
- ✅ Generated test set: `ml/data/make_test_generated.py` → `data/test_generated/`, 20 images (7 bus, 7 signs, 6 medicine) with places, signs, medicines and fonts not used in training. Untrained models: 256M 50 %, 500M 40 % (`results/generated_test_summary.md`). Easier than real photos (18–24 %), so always report it separately.

## Phase 3 — Fine-tuning (Weeks 7–9) 🔄
- 🔄 QLoRA on Kaggle, 256M first, then 500M on the same data. Written: `ml/train/finetune.py` (training), `ml/train/pack_kaggle.py`
  (makes `data/kaggle/vision-assist-train.zip`, no test photos inside), `ml/train/kaggle_finetune.ipynb`, `ml/tests/test_finetune.py`.
  Checked on the Mac with 8 photos as plain LoRA; the 4-bit part needs an NVIDIA GPU, so it was tested on Kaggle.
- ✅ Small check on Kaggle (2026-12-25, `data/kaggle/check/`, 16 photos): the whole notebook ran in 5 minutes. 4-bit works on the T4 and the
  loss fell in all 3 rounds (2.50 → 2.47 → 2.46). The score stayed the same (7 of 16 notes), as expected after only 6 updates.
- ✅ Full run of the 256M model on Kaggle (2026-12-25, 2 hours): private notebook `sivabala05/vision-assist-256m` (sent from `data/kaggle/full/`),
  all 1263 photos. Validation: 64 → 142 right of 203 counted photos (31.5 % → 70.0 %), see `results/val_summary.md`. Weak points: it never says
  "not sure", and it made up an expiry date on 8 of 13 strips without one. The loss values are missing from Kaggle's log: the next run must keep
  `trainer_state.json` (the last notebook cell deletes it with the checkpoints).
- ✅ 50-photo test of this model on the Mac (2026-12-25): 12 → 26 of 50 right (24 % → 52 %), notes 12 of 12, see `results/finetuned_summary.md`.
  Medicine (3 of 15) and bus (1 of 7) did not improve. On real buses it reads the number plate, because our drawn pictures show only a big board.
- 🔄 Fix bus: a detector that cuts out the board (YOLO26n, trained on Kaggle, `sivabala05/vision-assist-boards-yolo`). Medicine does not need it.
  First run (2026-12-26, 258 training photos): too weak, 8 of 48 boards found on 62 new test photos, mAP50 0.192.
  ✅ Second run (2026-12-27, 384 training photos): 22 of 48 boards found, mAP50 0.379 (640 px) and 0.386 (960 px). Chosen: 640 px, because the
  reading is about as good and it has less than half the pixels to look at. Score limit 0.45, from the validation photos. Still weak: 32 wrong boxes
  (10 of them touch a real board), and 6 of 29 photos without a board give a false alarm. `results/bus_boards.csv`.
  ✅ Reading the 33 test photos with a board (`results/bus_reading_*.csv`; right / wrong / not found):

  | OCR gets | route number | places |
  |---|---|---|
  | whole photo | 6 / 19 / 3 | 9 / 7 / 5 |
  | boards found by the detector | 7 / 5 / 10 | 11 / 4 / 5 |
  | boards found, with the two rules below | **5 / 1 / 16** | **13 / 1 / 6** |
  | boards marked by hand, with the two rules | 5 / 2 / 15 | 15 / 1 / 4 |

  ✅ Two rules (2026-12-28, `ml/detect/read_board.py`), both set on training and validation photos, not on the test photos:
  1. The town beside the bus company's name ("தமிழ்நாடு அரசுப்பேருந்து - விழுப்புரம்", "TNSTC - MADURAI") is the head office, so it is left out.
     The mistake was first seen on the test photos, so the places row is a little too good; the rule was made with 11 other photos.
  2. A route number needs an OCR score of 0.97. Of 21 numbers checked by eye this keeps 10 of 13 right ones and none of 8 wrong ones.
     It says "not found" more often, but a wrong bus number is worse. The last wrong one is 295 for "295 UD".
  ✅ In the app since 2026-12-28 (see Phase 4).
  Other way: put the drawn boards on real bus photos with other numbers around.
- ✅ 500M model on the same data (`sivabala05/vision-assist-train`, private), 2026-12-25, a bit over 2 hours: notebook
  `sivabala05/vision-assist-500m`, sent from `data/kaggle/run500/`. Validation: 82 → 163 right of 203 (40.4 % → 80.3 %). That is better than the
  256M model (142), mostly on medicine. Loss values and graph: `results/loss_ft_smolvlm2_500m.csv` and `.png`.
- ✅ 50-photo test of the 500M model on the Mac (2026-12-25): 9 → 20 of 50 right (18 % → 40 %). That is worse than the 256M model (26, 52 %):
  its gain on the drawn validation photos does not hold on real ones. ✅ Decided (Sivabalan, 2026-12-27): the 256M model on all phones.
- ✅ Test "cut out the board or label first, then read it" (2026-12-25; 256M model, 7 bus and 15 medicine test photos, parts marked and turned by
  hand): 4 → 9 of 22 right. Route number 2 → 5 of 6, medicine name 4 → 8 of 13. But wrong expiry dates 4 → 6. Table: `results/finetuned_summary.md`.
- ✅ Read the same photos with OCR (2026-12-25): expiry dates 4 right and 0 wrong (model 4 and 6), medicine name in the text on 12 of 13 strips
  (model 8), bus places 3 of 5 (model 1). Suggested: medicine from OCR on the whole photo, bus from the model and OCR on the cut-out board.
- ✅ List of medicine names (2026-12-26): `ml/ocr/medicine_match.py` picks the name out of the OCR text, with 1,651 ingredients and 179,907 brands from
  an open list. 115 new photos: 62 right, 1 wrong, 38 without a name, 14 correctly nothing. The date rule on 7 new photos: 4 right, 0 wrong.
  In the app since 2027-01-01. Table and limits: `results/finetuned_summary.md`.
- Evaluate: base vs fine-tuned vs base-paper model, per mode.
- ✅ Export: merged model → GGUF for llama.cpp (2026-12-27), in `models/ft_smolvlm2_256m/gguf/`. 8-bit is chosen: 279 MB and the same score as the
  original on the 50 photos (26 right). 4-bit is 229 MB, but gets 24 right and makes up expiry dates. Table: `results/finetuned_summary.md`.
  ⬜ Not in the app yet, and not timed on a phone.
- ✅ Small fast classifier for currency: `ml/train/currency_classifier.py` (MobileNetV3-Small, 7 values + "none"). Trained on our two public
  note sets; the second (`labels_currency_old_new.csv`, 315 photos, old + new designs) was added on 2026-12-25 for this classifier only.
  Test photos: 11 of 12 right, 1 "not sure", 0 wrong (first version 7 / 5 / 0; VLMs 25–50 %). Validation: 73 of 91 right, 18 "not sure",
  0 wrong; 0 false alarms on 53 photos without a note. About 0.01 s on the Mac CPU → `results/currency_classifier.csv`.
- ✅ Phone version: `ml/train/export_currency.py` → `models/currency_mobilenet.onnx`, same answers as the original. ⬜ Time it on the phones.

## Phase 4 — Flutter app, core (Weeks 10–13) 🔄
- 🔄 First version written (2026-12-25), see `app/README.md`: home, voice choice, settings, camera guidance by voice and vibration,
  rupee-note answer, tablet times with daily reminders. Photo preparation
  gives the same answer as Python on 12 of 12 test notes.
- ✅ English only on the screen; the voice speaks Tamil, English, Malayalam or Hindi. ✅ Code for Windows next to Android and iPhone.
- ✅ Code check clean, 43 app tests pass on the Mac (pretend phone and pretend Windows computer). ✅ Android and Windows apps built on GitHub (2026-12-27), with the rupee-note model inside. ⬜ Not yet tried on a real device.
- ✅ Look: the Apple-like glass look is approved and built into all screens (2026-12-27). Contrast of words on glass at least 7.4:1, measured on the drawn
  screens. The pieces do not flow from one screen to the next as on the preview page; the screens fade. ⬜ Time the glass on the Samsung M31.
- ⬜ Tamil, Malayalam and Hindi sentences (`app/assets/speech/sentences.json`) need a check by people who speak them.
- ⬜ Next: install it on the Samsung M31 (files: GitHub → Actions → newest App run → Artifacts), then tune the limits in `app/lib/look/aimer.dart` on the three phones.
- ✅ Bus in the app (2026-12-28, `app/lib/read/bus/`): the detector guides to the board, then OCR reads it on the device. The app's own code on the 33
  test photos: numbers 6 right, 1 wrong, 15 not found; places 13 right, 2 wrong, 5 not found (`results/bus_reading_app.csv`). 59 app tests pass.
  ⬜ Not tried on a phone: how long one photo takes on the Samsung M31, and the live aiming at a moving bus.
  ✅ The three bus models (22 MB) are in git for the builds (approved 2026-12-28), and the repo has a licence: AGPL-3.0, because of YOLO26.
- ✅ Medicine in the app (2027-01-01, `app/lib/read/medicine/`): name and expiry date with OCR, never from the VLM. Measured with
  `ml/ocr/eval_medicine_reading.py` (`results/medicine_reading.csv`): 15 test strips: name 12 right, 0 wrong, 1 silent; date 2 right, 0 wrong, 4 silent.
  33 strips from the web: name 15, 0, 4; date 2, 0, 2. 80 drawn strips, turned in all directions: name 65, 0, 1; date 48, 0, 1.
  The app's own code gives the same names on all 48 real strips and the same date on 47 (on the other one the app is right). 67 app tests pass.
  The first OCR test found 4 dates on the test strips, because it read the photo in four directions; two looks are quicker but miss some stamps.
  ⬜ Not tried on a phone: how long a strip takes on the M31. ⬜ The strength (500 mg) is not said yet.
- ✅ Fixed (2027-01-01): in the build of 2026-12-28 Bus did not work ("Camera is off"), because `assets/bus/` was not in `pubspec.yaml`. A test checks it now.
- ✅ Read in the app (2027-01-01, `app/lib/read/text/`): Tamil and English signs with OCR, largest letters first. Measured with
  `ml/ocr/eval_text_reading.py` (`results/text_reading.csv`): main word right on 7 of 9 test signs and 7 of 7 drawn ones. On 30 web signs, 182 rows:
  121 exact, 55 with a letter wrong, 6 wrong. The app's own code: 121, 57, 7. 84 app tests pass.
  ⬜ About half of the Tamil rows have a letter wrong: a list of common sign words could correct them. ⬜ Hindi is not read. ⬜ Not tried on a phone.
- ✅ Fixed (2027-01-01): photos are opened with Flutter's own decoder and lines are cut out more smoothly. Before, the app read worse than our Python tests.
- ✅ Fixed (2027-01-01): the Android build failed at random, because Flutter sometimes writes the package name with two extra marks.
- ✅ Around me in the app (2027-01-01, `app/lib/read/scene/`): the 256M model in 8-bit with llama.cpp (package llamadart). It only names things from a
  fixed list. Smaller picture size: 6 times faster, as many things named. On 42 new web photos 103 things were named, about 2 of them wrong (checked by
  eye). Main thing found on 3 of 7 test photos. 100 app tests pass.
  ⬜ It misses things, also people and cars. ⬜ The speed on the M31 is not known. ⬜ Words in Tamil, Malayalam and Hindi not checked by speakers.
- ⬜ Still missing: volume button, voice commands.
- One Flutter codebase for Android (Samsung M31), iPhone (17 Pro, 12) and Windows.
- Live camera, tiny detector + quality check, beep/vibration guidance, auto-capture.
- Mode router, on-device VLM (llama.cpp), confidence/safety check, TTS in four languages.
- Triggers: voice, double-tap, volume button; TalkBack/VoiceOver support.
- Device-tier check: the same 256M VLM everywhere, less work on weaker phones (e.g. frosted glass instead of the shader).

## Phase 5 — New modules (Weeks 14–16) 🔄
- ✅ **Obstacle alert, called Walk, in the app's code** (2027-01-02, `app/lib/walk/`): Depth Anything V2 Small finds the nearest thing in the way, YOLO26n names
  it, the app taps and says "Person, 2 metres" or "Stop walking". On pictures that it was not tuned on: 7 of 7 things nearer than 2.5 m and 10 of 14 at 2.5 to 3.5 m
  found, 6 false warnings in 100 pictures (`results/walk_summary.md`). 124 app tests pass.
  ⬜ It misses steps, holes, glass and thin things. ⬜ False warnings when the pictures are blurred. ⬜ Speed on the M31 not known. ⬜ Not tried while walking. ⬜ New
  Tamil, Malayalam and Hindi sentences not checked by speakers. Idea: the tilt sensor of the phone for a surer ground.
- **Medicine reminder & verification** (daily reminders and dose marks are written, scanning is not): voice scheduling, notifications, scan-and-match, expiry check, dose log.

## Phase 6 — Evaluation, report, demo (Weeks 17–20) ⬜
- Accuracy per mode, latency per device, accuracy vs distance, hazard warning range.
- Comparison table vs base paper (~27 s/frame on a phone CPU).
- Report chapters, slides, demo script, viva Q&A.

## Decisions so far
| Decision | Choice | Why |
|---|---|---|
| Base model | SmolVLM2 family (256M / 500M) | Small enough for phones; same family as base paper |
| Fine-tuning | QLoRA | Trains on free GPUs; standard, citable method |
| App framework | Flutter | One codebase for Android, iPhone and Windows |
| On-device VLM runtime | llama.cpp (GGUF) | Runs on Android, iOS and Windows |
| Detector / depth | YOLO26n + Depth Anything V2 Small via LiteRT/ONNX/Core ML | Fast, runs on phone GPU/NPU. YOLO26n is about 2.4M parameters and needs no NMS step; it finds objects, it does not read text or describe scenes. Licence AGPL-3.0: keep our code open |
| Screen text | English only (2026-12-25) | Blind users listen; only the voice needs their language |
| Voice | Device's own TTS in Tamil, English, Malayalam, Hindi; else our own clips (Tamil, Malayalam) | Offline. Many Windows computers and some phones have no Tamil voice, and Windows has none for Malayalam |
| Tamil reading | Offline Tamil OCR (PaddleOCR PP-OCRv5 mobile), not the VLM | SmolVLM2 tokenizer has no Tamil (~2 tokens/char); 0 Tamil words read in baseline |
| Fine-tuning order | 256M first, then 500M | 256M as accurate as 500M at base and ~30 % faster; device choice made after fine-tuning |
| VLM on the phones (2026-12-27) | Fine-tuned 256M on all phones | 26 of 50 real photos right, the fine-tuned 500M only 20 |
| Look of the app (2026-12-27) | Glass over a quiet sea, Apple-like | Chosen by Sivabalan from the preview page |
| Medicine expiry/strength | Speak only if OCR confirms | Every base model invented expiry dates |
| Tamil OCR correction | Fuzzy-match OCR words to a place-name / bus-stop list | PaddleOCR misses were 1–2 letters off (e.g. தாமிபர்ம் → தாம்பரம்) |
| Test-set source (Phase 1) | 40 Wikimedia Commons photos + 10 own iPhone medicine strips | Start without waiting for photos; open licences recorded |
