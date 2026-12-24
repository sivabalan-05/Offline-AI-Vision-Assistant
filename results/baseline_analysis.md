# Phase 1 baseline: failure analysis and decisions (task 1.9)

Date: 2026-12-19. Scores: `results/baseline_summary.md`. Answers: `results/base_*.csv`.

## Setup
- **Test set:** 30 photos from Wikimedia Commons (open licences, list in `data/test_set/sources.csv`):
  currency 9, medicine 5, bus 5, text (Tamil road/street signs) 6, scene 5.
  These are cleaner than a blind user's photos, and 4 currency images are official RBI scans,
  so real-world accuracy will be **lower** than below.
- **Run:** MacBook Air M4, PyTorch on MPS, float32, greedy decoding, max 96 new tokens.
- **Scoring:** keyword match (`ml/baseline/score.py`); numbers must match whole numbers; bus needs route
  **and** destination.
- **Prompt change before the final run:** the medicine prompt used to say "for example 650 mg", and two models
  copied "650 mg" into their answers. The example was removed. The same prompts will be used for the fine-tuned model.
- With 30 photos, one photo = 3.3 %. Differences under ~10 % between models are not meaningful.

## Overall
| Model | Accuracy | Mean latency (Mac) |
|---|---|---|
| SmolVLM2-500M (base) | 23.3 % | 2.53 s |
| SmolVLM2-256M (base) | 33.3 % | 1.77 s |
| Smol-VL-BLV (base paper, 500M fine-tuned) | 33.3 % | 2.29 s |

No model is usable as it is. The base paper's fine-tuning did **not** help on Indian tasks (same as 256M).

## Failures per mode

| Mode | What goes wrong | Accuracy |
|---|---|---|
| Currency | 500M falls into a digit loop ("1000000000…") on 5/9 notes. A repetition penalty (1.3) did not fix it (still 2/9). 256M and base paper guess common values ("500 rupees", "100 rupees" for a 10-rupee note). Models sometimes read the **serial number** instead of the value ("8AN 703665"). | 22–56 % |
| Medicine | Brand names often misread ("Neorex", "Neolax" for Neorelax). **Every model invents expiry dates** (e.g. "01/04/2020", "2008-08-28") that are not on the pack. | 20–60 % |
| Bus | All models read the **fleet/registration number** ("CDI 2388", "ENI 1566", "ADJ 1737") instead of the route number. Only 256M read "21G" and "34-A". No model read a Tamil destination. | 0–20 % |
| Text (Tamil) | 256M outputs Telugu-looking gibberish for Tamil. 500M reads only the English line or says "No text". Base paper describes the sign ("a green sign … 1 kilometer ahead") instead of reading it. **No model produced a single correct Tamil word.** | 0–33 % (English lines only) |
| Scene | Base paper repeats "approximately 1 meter ahead" for everything (a template, not a real distance). Base models describe trees/signs and miss obstacles (auto-rickshaw, parked scooters). | 20–40 % |

## Why Tamil fails: the tokenizer
SmolVLM2's tokenizer has no Tamil vocabulary; Tamil is split into bytes:

| Text | Characters | Tokens |
|---|---|---|
| Central Bus Stand | 17 | 3 |
| மத்திய பேருந்து நிலையம் | 23 | 41 |
| Papanasam | 9 | 4 |
| பாபநாசம் | 8 | 15 |

Tamil costs ~2 tokens per character vs ~0.3 for English (about 6–14× more). A 256M/500M model must learn
Tamil spelling byte by byte, so a few hundred training photos will not make it read Tamil reliably,
and every Tamil answer is slow to generate.

## Decisions

1. **Tamil text → dedicated offline OCR, not the VLM.** Text mode and bus destinations use a Tamil+English OCR
   model on the phone (candidates to test in Phase 2: PaddleOCR Tamil model, Tesseract `tam`).
   The VLM handles English, layout, and "what is this" questions. This extends the existing "fast OCR first"
   rule in DESIGN_NOTES §1 from medicine/text to all Tamil reading.
2. **Model size: fine-tune 256M first, then 500M on the same data.** At base level 256M is as accurate as the
   others and ~30 % faster, and it trains faster on Kaggle. 500M is still trained because fine-tuning may
   benefit it more; the per-device choice (DESIGN_NOTES §6) is made from **fine-tuned** results, not these.
3. **Currency → small classifier (already planned).** The VLM fails even with decoding fixes, so currency must
   not depend on it. VLM currency answers are only a fallback.
4. **Medicine safety rule:** never speak an expiry date or strength that OCR did not also read. Training data
   must include strips where expiry is **not visible**, labelled "not visible", so the model learns to abstain.
5. **Bus → teach "which number is the route".** Training labels mark the route number and destination only,
   with fleet/registration numbers present in the image as distractors. Use detect-then-crop (DESIGN_NOTES §3).
6. **Scene distances come from the depth model (Depth Anything V2), not the VLM.** The base paper's
   "1 meter ahead" template shows a VLM alone cannot judge distance.

## Phase 2 dataset priorities (from these failures)
| Priority | Category | Why |
|---|---|---|
| 1 | Tamil signboards/text (OCR testing + VLM) | 0 correct Tamil words from any model |
| 2 | Bus route boards (route + destination labels, with distractor numbers) | 0–20 %, wrong number read |
| 3 | Medicine strips, incl. hidden/absent expiry | Invented expiry dates = safety risk |
| 4 | Rupee notes, both sides, all denominations (classifier) | 22–56 %, guesses common notes |
| 5 | Scene/obstacles | Handled mostly by detector + depth module |

## Open items
- Measure phone latency (iPhone 17 Pro, iPhone 12, Samsung M31) after GGUF export; Mac latency here is
  not comparable to the base paper's 27 s/frame on a phone CPU.

## Update 2026-12-24: test set grown to 50 photos
The text above describes the first 30 photos. Added 20: 10 own iPhone medicine strips (torn, sideways, glare) and
10 Wikimedia photos. `baseline_summary.md` now covers all 50. Only the new photos were run; prompts and models are the same.

| Model | First 30 | New 20 | All 50 | Own medicine strips |
|---|---|---|---|---|
| SmolVLM2-256M | 33.3 % | 10.0 % | 24.0 % | 0 of 10 |
| SmolVLM2-500M | 23.3 % | 10.0 % | 18.0 % | 1 of 10 (P-650) |
| Smol-VL-BLV | 33.3 % | 10.0 % | 24.0 % | 0 of 10 (said "not visible" for all) |

- Real strips are much harder than the web photos. 500M invents strengths and dates ("1000 mg", "2005-05-05").
- Both 500M models read the number plate (1856) as the route of bus 347.
- Two keywords were corrected after reading the answers: Chymury was too loose ("trypsin" accepted an invented name),
  P-650 was too strict (it refused "2027 JUN"). One 500M answer became wrong and one became right, so totals did not change.
- Labels were read from the photos by AI; Sivabalan still has to check them against the strips.
