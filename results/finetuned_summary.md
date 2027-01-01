# Baseline results

| Model | Mode | Images | Accuracy | Abstained | Wrong | Mean latency (s) | Median latency (s) | Errors |
|---|---|---|---|---|---|---|---|---|
| base_paper_smolvlblv | currency | 12 | 50.0% | 0.0% | 50.0% | 1.72 | 1.67 | 0 |
| base_paper_smolvlblv | medicine | 15 | 6.7% | 80.0% | 13.3% | 2.15 | 2.05 | 0 |
| base_paper_smolvlblv | bus | 7 | 0.0% | 0.0% | 100.0% | 2.20 | 2.19 | 0 |
| base_paper_smolvlblv | text | 9 | 22.2% | 11.1% | 66.7% | 2.81 | 2.76 | 0 |
| base_paper_smolvlblv | scene | 7 | 42.9% | 0.0% | 57.1% | 2.75 | 2.79 | 0 |
| base_paper_smolvlblv | **ALL** | 50 | 24.0% | 26.0% | 50.0% | 2.26 | 2.13 | 0 |
| base_smolvlm2_256m | currency | 12 | 50.0% | 0.0% | 50.0% | 1.38 | 1.25 | 0 |
| base_smolvlm2_256m | medicine | 15 | 20.0% | 0.0% | 80.0% | 1.82 | 1.63 | 0 |
| base_smolvlm2_256m | bus | 7 | 14.3% | 0.0% | 85.7% | 1.63 | 1.64 | 0 |
| base_smolvlm2_256m | text | 9 | 0.0% | 0.0% | 100.0% | 1.95 | 1.68 | 0 |
| base_smolvlm2_256m | scene | 7 | 28.6% | 0.0% | 71.4% | 1.77 | 1.77 | 0 |
| base_smolvlm2_256m | **ALL** | 50 | 24.0% | 0.0% | 76.0% | 1.70 | 1.65 | 0 |
| base_smolvlm2_500m | currency | 12 | 25.0% | 0.0% | 75.0% | 2.40 | 2.17 | 0 |
| base_smolvlm2_500m | medicine | 15 | 20.0% | 0.0% | 80.0% | 2.58 | 2.29 | 0 |
| base_smolvlm2_500m | bus | 7 | 0.0% | 0.0% | 100.0% | 2.15 | 2.19 | 0 |
| base_smolvlm2_500m | text | 9 | 22.2% | 55.6% | 22.2% | 2.16 | 1.91 | 0 |
| base_smolvlm2_500m | scene | 7 | 14.3% | 0.0% | 85.7% | 2.49 | 2.30 | 0 |
| base_smolvlm2_500m | **ALL** | 50 | 18.0% | 10.0% | 72.0% | 2.39 | 2.24 | 0 |
| ft_smolvlm2_256m | currency | 12 | 100.0% | 0.0% | 0.0% | 1.42 | 1.40 | 0 |
| ft_smolvlm2_256m | medicine | 15 | 20.0% | 33.3% | 46.7% | 1.84 | 1.78 | 0 |
| ft_smolvlm2_256m | bus | 7 | 14.3% | 28.6% | 57.1% | 1.70 | 1.70 | 0 |
| ft_smolvlm2_256m | text | 9 | 66.7% | 0.0% | 33.3% | 1.78 | 1.70 | 0 |
| ft_smolvlm2_256m | scene | 7 | 57.1% | 0.0% | 42.9% | 1.72 | 1.72 | 0 |
| ft_smolvlm2_256m | **ALL** | 50 | 52.0% | 14.0% | 34.0% | 1.69 | 1.71 | 0 |
| ft_smolvlm2_500m | currency | 12 | 91.7% | 0.0% | 8.3% | 1.68 | 1.69 | 0 |
| ft_smolvlm2_500m | medicine | 15 | 13.3% | 6.7% | 80.0% | 2.20 | 2.06 | 0 |
| ft_smolvlm2_500m | bus | 7 | 0.0% | 42.9% | 57.1% | 2.07 | 2.07 | 0 |
| ft_smolvlm2_500m | text | 9 | 33.3% | 0.0% | 66.7% | 2.04 | 2.02 | 0 |
| ft_smolvlm2_500m | scene | 7 | 57.1% | 0.0% | 42.9% | 2.12 | 2.12 | 0 |
| ft_smolvlm2_500m | **ALL** | 50 | 40.0% | 8.0% | 52.0% | 2.02 | 2.04 | 0 |

`ft` means fine-tuned by us: trained on Kaggle, tested on the Mac on 2026-12-25. The first three models were not trained by us.

- **Small model (256M):** 12 → 26 of 50 photos right (24 % → 52 %). 15 photos became right and 1 became wrong.
- **Big model (500M):** 9 → 20 of 50 photos right (18 % → 40 %). 16 photos became right and 5 became wrong.
- **Small against big:** 7 photos are right only with the small model, 1 only with the big one. Part of that can be luck (p = 0.07), but the big
  model is not better on real photos. On the validation photos it was better (80 % against 70 %), but most of those are drawn. It is also bigger
  and slower (2.0 s against 1.7 s per photo on the Mac). So the small model is the better choice for the phone.
- **Bus:** the big model reads the number plate or the fleet number on 6 of the 7 photos, the small one on 4 (1306 instead of 56N). Our drawn
  training pictures show one big board and no bus, so the models never learned to look for the board. Ways to fix it: a detector that cuts out
  the board first, or training boards on real bus photos with other numbers around.
- **Medicine:** both misread small or shiny print. The big model named a wrong medicine on 5 of the 15 strips (for example "Omeprazole" on iron
  tablets), and the small one gave a wrong expiry date on 4. So a name or a date must only be spoken if OCR finds the same one.
- **"Abstained" looks better than it is:** an answer counts as abstained when one part says "not visible", even if the rest is wrong.
  Neither model ever said "not sure".
- 50 photos are few (7 to 15 per type), so the numbers per type are rough.

## Test: cut out the board or label first (2026-12-25)

The trained small model (256M) read the 7 bus and 15 medicine photos again, but this time only the part with the board or the label. The parts were
marked **by hand**, and 8 of them were also turned upright. So this shows what a perfect detector would give; a real one will do worse.
Answers and boxes: `ft_smolvlm2_256m_cutouts.csv`.

| | Whole photo | Cut out | Cut out and turned upright |
|---|---|---|---|
| Bus photos right (of 7) | 1 | 2 | 2 |
| Route number right (of 6 with a number to check) | 2 | 4 | 5 |
| Medicine photos right (of 15) | 3 | 4 | 7 |
| Medicine name right (of 13 with a readable name) | 4 | 6 | 8 |
| Expiry dates right / wrong | 2 / 4 | 3 / 6 | 4 / 6 |

- **All 22 photos:** 4 → 9 right (6 became right, 1 became wrong). Few photos, so part of it can be luck (p = 0.13).
- **Bus:** the model no longer reads the number plate. Wrong numbers fell from 5 to 1 of 7 buses. The destination did not get better (1 of 5):
  most of them are in Tamil letters, which the model cannot read, so they need the Tamil OCR.
- **Medicine:** names and strengths got better, but the model also gave more dates, and more of them were wrong. Worst case: a strip that expired in
  05/2020 (`med_thio.jpg`) was read as 01/2028. So a date must only be spoken if OCR finds the same one.
- **Turning matters:** 3 of the 6 new right answers came only after turning the strip upright, so the app has to find the direction too.
- **Speed:** the same as with the whole photo (1.8 s on the Mac).

## Test: read the same photos with OCR (2026-12-25)

PaddleOCR (PP-OCRv5 mobile with the Tamil recogniser, the small phone version) read the same 22 photos, whole and cut out. Strips were read in all
four directions, because a strip can lie in any direction. Only texts with a score of 0.7 or more count (0.5 to 0.8 gives almost the same
numbers). Readings: `ocr_cutouts.csv`.

| | Model, whole photo | Model, cut out and turned | OCR, whole photo | OCR, cut out |
|---|---|---|---|---|
| Expiry dates right / wrong (8 strips show one) | 2 / 4 | 4 / 6 | **4 / 0** | 3 / 0 |
| Medicine name (of 13) | 4 | 8 | **12** | 12 |
| Route number (of 6) | 2 | **5** | 2 | 3 |
| Bus place (of 5) | 1 | 1 | 3, and 1 wrong | **3** |

- **Expiry date: use OCR only, never the model.** OCR gave no wrong date. On the other 4 strips it found no sure date, so the app must say that.
- **Rule for the date:** it must stand right after "EXP" in the same line, or there must be two different dates (then the later one is the expiry).
  A first, weaker rule once took the manufacture date, when only two directions were read. The strict rule was made after seeing that,
  so it must be checked on new strips.
- **Medicine name:** the right name is somewhere in the OCR text on 12 of 13 strips. To pick it out, the app needs a list of medicine names, like the
  list of place names. When model and OCR agreed on a name, 8 were right and 2 were the name of the company (Sandoz, Cipco).
- **Medicine needs no cutting:** OCR reads the whole photo as well as the cut-out.
- **Bus needs the cutting:** on the whole photo, OCR also reads the fleet number and the number plate, so 2 wrong numbers were "confirmed" (1306, 1737).
  On the cut-outs, model and OCR agreed on 3 numbers, and all 3 were right.
- **Size of the board:** the cut-outs were enlarged to 960 pixels, which is too much for tiny ones. At double size OCR also read 34-A (4 of 6).
- **Still not read by OCR:** the two LED boards and the tilted board of bus 347.
- 22 photos are few, and the speed on a phone is not known yet.

## Test: pick the medicine name out of the OCR text (2026-12-26)

`ml/ocr/medicine_match.py` compares the OCR text with two lists: 1,651 ingredients (what is inside, e.g. Loperamide) and 179,907 brands (the name on
the front, e.g. Eldoper). `ml/data/make_medicine_names.py` makes both from the open
[Indian Medicine Dataset](https://github.com/junioralive/Indian-Medicine-Dataset) (MIT licence, `data/medicine_LICENSE.txt`).

- **Ingredient:** a long name may have 1 or 2 wrong letters, but only if no other ingredient is as near.
- **Brand:** every letter must be right, it must stand in one line, and its ingredients must be printed on the strip too.
- **Sure:** every ingredient was read without a wrong letter, or the brand confirms it. The app may say the name.
- **Maybe:** a corrected name, or a brand alone. The app must say "maybe" and ask the user to check.
- **Nothing fits:** no name. A wrong medicine name is worse than none.

**First test (93 photos): not good enough.** 4 of the 15 test strips got a wrong name, for example the brand "P 500" next to the right ingredient
paracetamol (from "I.P. 500 mg"), or "Pantonol" from two torn lines. The rules were made stricter because of these photos, so they are no fair test any more.

**Second test (115 new photos):** rules frozen first, printed names noted by eye before the matcher ran (`medicine_match.csv`).

| New photos | Right | Wrong | Name printed, none said | No name to read, none said |
|---|---|---|---|---|
| Strips and boxes, Wikimedia Commons (33) | 16 | 0 | 3 | 14 |
| Boxes, phone photos from Egypt (24) | 17 | 1 | 6 | 0 |
| Cut-out brand names from pharmacies in India (58) | 29 | 0 | 29 | 0 |

- **The wrong one:** the box "Phenadone" shows no ingredient, and its name is one letter away from phenazone. It was even "sure". The rule for
  "sure" above was added after that. It changes no name, only sure or maybe: on the 57 new photos of strips and boxes it now says 24 names as sure
  (all right) and 10 as maybe (9 right).
- **Our 15 test strips now:** 12 of 13 names right, 0 wrong (model alone: 4, with cutting out 8). But the rules were changed after looking at them.
- **Half of the Indian brand names get no answer:** 20 are not in the list, 6 are too short to be safe, and OCR misread 3. The brand alone is never "sure".
- **Date rule on new photos:** 7 show a date: 4 right, 0 wrong, 3 without an answer. On 120 drawn strips: 83 right, 1 wrong, 1 without an answer.
  The wrong one was blurred and had a score of 0.89, while nearly all right ones had 0.92 or more. So a date should need a score of 0.9.

Limits: the list has at most 2 ingredients per medicine and lacks many vitamins and products sold without a prescription. "Right" means
that every name we say is on the photo, but 3 of the 33 right answers on new strips and boxes miss an ingredient that OCR did not read.
Only 5 of the new photos with a name on a strip or box are from Indian makers (all 5 right, two show the same box). Photo sources (CC BY 4.0):
[boxes](https://data.mendeley.com/datasets/bjy2svvmn8), [brand names](https://data.mendeley.com/datasets/sdfcbmjfnd).

## Test: the whole medicine mode, as in the app (2027-01-01)

`ml/ocr/read_medicine.py` uses the same model files as the app. It looks at the photo twice (as it is and turned by a quarter), not four times.
Table made by `ml/ocr/eval_medicine_reading.py`, answers in `medicine_reading.csv`:

| Photos | | Right | Wrong | Silent | Not on the photo, not said |
|---|---|---|---|---|---|
| Our 15 test strips | name | 12 | 0 | 1 | 2 |
| | expiry | 2 | 0 | 4 | 9 |
| 33 strips from the web (`data/medicine_strips.csv`) | name | 15 | 0 | 4 | 14 |
| | expiry | 2 | 0 | 2 | 29 |
| 80 drawn strips, turned in all directions | name | 65 | 0 | 1 | 14 |
| | expiry | 48 | 0 | 1 | 31 |

- **Date rule made stricter:** never the date after "MFG"; two dates without "EXP" must be a year apart; "05/06/2027" is June, because in India the
  day comes first. The first came from a drawn strip on which the date of making was said, the second from two strips in one test photo.
- **Names:** the brand "Rablet" alone is rather a misread "tablet". The 208 photos above still give the same names.
- **Few real dates:** only 10 of the 48 real photos show one, so "0 wrong" is a good sign but no proof. The app always adds "Ask someone to be sure".

## Test: the whole read mode, as in the app (2027-01-01)

Made by `ml/ocr/eval_text_reading.py`; answers in `text_reading.csv`, the app's own answers in `text_reading_app.csv`.

| Photos | Result |
|---|---|
| 9 test signs | main word right on 7. Nothing said on the curved blue sign, a misspelled name on the Trichy board |
| 7 drawn signs (words not used in training) | 7 right |
| 30 web signs (`data/sign_photos.csv`), 96 English rows | 83 exact, 12 with a letter wrong, 1 wrong |
| the same signs, 86 Tamil rows | 38 exact, 43 with a letter wrong, 5 wrong |

- **Limits:** chosen on the 30 web signs, not on the test signs: a score of 0.92 for Tamil and 0.95 for English. Below them every third text was wrong.
- **The app read worse than Python at first** (107 exact rows, 10 wrong), because it opened JPEG photos with coarser colours. Now 121 exact, 7 wrong.
- Six more web photos have too much small print to check by eye, or none that can be read. They are in the files but not counted.

## Smaller files for the phone (GGUF, 2026-12-27)
The fine-tuned 256M model, converted with llama.cpp (build b13731) and run with llama-server on the same 50 test photos.
A model has two files: the language part and the picture part.

| Language / picture part | Size | Right | Not sure | Wrong | "No date" turned into a made-up expiry date |
|---|---|---|---|---|---|
| Original (Transformers) | 513 MB | 26 (52 %) | 7 | 17 | – |
| 16-bit / 16-bit | 518 MB | 26 (52 %) | 7 | 17 | 1 photo |
| **8-bit / 8-bit (chosen)** | **279 MB** | **26 (52 %)** | **7** | **17** | 2 photos |
| 4-bit / 16-bit | 315 MB | 24 (48 %) | 4 | 22 | 6 photos |
| 4-bit / 8-bit | 229 MB | 24 (48 %) | 4 | 22 | 6 photos |

The last column counts medicine photos where the original says "Expiry: not visible" and the smaller file gives a date. A wrong date is dangerous,
so 4-bit is not used. Even the 8-bit file does it sometimes: an expiry date still needs OCR to confirm it.
The seconds in the CSV files are not a speed test: two models ran at once on a busy Mac. Speed must be measured on the phones.

Repeat: `python ml/baseline/run_baseline.py --backend llamacpp --model <text>.gguf --mmproj <picture>.gguf` (`LLAMA_SERVER` = path of llama-server).
Tables: `results/gguf_256m_*.csv`.

## Around me, as in the app (2027-01-01)

**Picture size.** SmolVLM2 enlarges each photo to 2048 points and looks at up to 17 pieces. A smaller size is much faster. 8-bit model, 4 threads on the
processor of the Mac; things counted on 42 web photos of streets and rooms (`data/scene_photos.csv`):

| Size | Seconds per photo | Things named | of them people, animals, vehicles, stairs, fire |
|---|---|---|---|
| 2048 | 12.5 | 96 | 33 |
| 1024 | 4.7 | 98 | 32 |
| **512 (chosen)** | **2.0** (1.3 in the app) | 96 | 33 |

**What the app says** (`scene_app.csv`, made by `app/tool/scene_check_test.dart`; the count differs a little because the app makes the photo smaller itself):
- 42 web photos: 103 things named, about 2 of them wrong. Checked by eye by the developer's AI assistant, not by a second person.
- It misses things: on one street it did not name the people and cars, next to a tea stall not the bus.
- 7 test photos: main thing named on 3 (4 with the large size and the whole sentence). Silent on 1.

**Why only names of things are said:** the free sentences had a car on the wrong side, made-up brand names and made-up words on signs. On 10 blurry VizWiz
photos the model never said "not sure". So the app says only things from a fixed list, never a direction, and always that it is a guess.
