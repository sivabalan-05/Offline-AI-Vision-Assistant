# Synthetic OCR check and place-name correction (Phase 2, Dec 2026)

## 1. Can PaddleOCR read the synthetic images?
`python ml/data/check_synthetic_ocr.py`, 600 images, about 2.5 minutes on the Mac (3 at a time).
The backgrounds are the cleaned lab frames (faces blurred, email screens removed). "Near" = similarity >= 0.75.

| | Bus boards | Signs |
|---|---|---|
| Main name read, Tamil **or** English (near) | 280/300 (93 %) | 298/300 (99 %) |
| Tamil name (near) | 271/300 (90 %) | 286/289 (99 %) |
| Tamil name (every letter right) | 215/300 (72 %) | 263/289 (91 %) |
| Route number | 278/300 (93 %) | - |
| Route number **and** Tamil destination (near) | 262/300 (87 %) | - |

| Bus board style | Tamil name (near) | Route number |
|---|---|---|
| Printed | 73/74 (99 %) | 73/74 (99 %) |
| Painted | 100/103 (97 %) | 101/103 (98 %) |
| LED | 98/123 (80 %) | 104/123 (85 %) |

- The Tamil text is drawn correctly: a broken font would fail everywhere.
- LED boards are the hardest. Motion blur (86 %) and low light (89 %) hurt more than other faults (no fault: 98 %).
- Small boards are not harder here (bus 88 % vs 91 %), because the generator adds fewer faults to small boards.
- A few signs count as misses only because OCR gave the two words in the wrong order (நிலையம் தபால்).
- **Synthetic images are easier than real photos** (computer fonts, flat boards). Real photos: 4/7 Tamil exact.

## 2. Fixing OCR mistakes with the place-name list
`ml/ocr/place_match.py` compares every 1-3 OCR words with the names in `data/place_names.csv`.
Limits were chosen on the synthetic images (`python ml/ocr/eval_place_match.py`):

| Threshold | Right place found | Images with a wrong name |
|---|---|---|
| 1.00 (exact only) | 354/401 (88 %) | 0/410 |
| **0.85 = sure** | 372/401 (93 %) | 0/410 |
| **0.80 = maybe** | 377/401 (94 %) | 12/410 (2.9 %) |
| 0.75 | 379/401 (95 %) | 39/410 (9.5 %) |

- **Sure (>= 0.85):** speak the name. **Maybe (0.80-0.85):** speak "maybe ..., please verify". Lower: give no name.
- Words under 6 letters must match exactly. Without this rule "Nagar" became "T. Nagar" (24 images).
- Below 0.80, shared words cause errors: தபால் நிலையம் (post office) looks like ரயில் நிலையம் (railway station).

**Real test photos (Tamil keyword):** 4/7 before; still 4/7 with sure matches only; 6/7 when "maybe" matches count.
The two fixed photos are bus 21G (தாமிபர்ம் -> தாம்பரம், 0.82) and Trichy bus stand (0.83).

## 3. Real Tamil word photos (IndicSTR12-Tamil, 1901 words)
`python ml/ocr/real_words_test.py`. The words are already cut out, so this tests reading only.

| | Exact | Near (>= 0.75) |
|---|---|---|
| All 1901 words | 826 (43 %) | 1231 (65 %) |
| Horizontal words at least 24 px high (1410) | - | 72 % |

- **Real signs are much harder than synthetic ones** (65 % near, against 90-99 %). Use this number in the report.
- In 479 of 1901 answers (25 %) the OCR wrote English letters inside a Tamil word (ஆண்கள் -> ejginகcn).
- Words under 16 px high are almost never read, so the app must crop from the full-size photo, not a shrunk one.
- The dataset photos come from Google Images; some words may also be in PaddleOCR's own training data (unknown).
- Next idea: fine-tune the Tamil recogniser on these words, keeping some of them aside as a test.

## Limits
- Only 7 real Tamil photos, so 6/7 is a sign that it helps, not proof.
- The first try used 0.75, and its test-photo result was seen before the final limits were set. The limits come
  from the synthetic table, but the own iPhone photos (task 1.10) should be used as a fresh check.
- The 0.85 and short-word rules were set and measured on the same synthetic images, so real errors will be higher.
- The synthetic names come from the same list, so every one can be matched. A real place outside the list can't be corrected.
- "Wrong name" is not counted on bus boards that also show an origin or via place, as labels.csv does not list those.
