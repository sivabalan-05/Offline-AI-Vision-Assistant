# Offline Tamil OCR test (Phase 2, Dec 2026)

**Question:** the base VLMs read no Tamil at all (baseline). Can an offline OCR engine that runs on
a phone read the Tamil on our test photos instead?

**Setup:** `python ml/ocr/tamil_ocr_test.py --md results/ocr_tamil_summary.md` on the 11 `text` + `bus`
photos (7 of them have a Tamil keyword). Full photos, no cropping. Mac M4 CPU. Raw output: `results/ocr_tamil.csv`.

| Engine | Tamil keyword exact (of 7) | Tamil near, >= 0.75 (of 7) | Any keyword (of 11) | Avg s/photo (Mac CPU) | Model size |
|---|---|---|---|---|---|
| Tesseract 5, tessdata_fast (tam+eng) | 1 | 1 | 1 | 0.24 | 3.2 MB (tam) |
| Tesseract 5, tessdata_best (tam+eng) | 1 | 1 | 1 | 0.50 | 6.0 MB (tam) |
| **PaddleOCR 3, PP-OCRv5 mobile det + Tamil mobile rec** | **4** | **5** | **6** | 1.56 | 4.8 + 7.7 MB |

"Near" = best similarity between the Tamil keyword and 1–3 OCR words (difflib ratio). >= 0.75 means only a
letter or two is wrong.

## What we saw
- **Tesseract fails on photos of signs.** It is built for scanned pages: on street photos it prints mostly
  noise (`ன்‌ yh “sf = அணை ...`). It read only ஈச்சங்குடி, on the cleanest sign.
- **PaddleOCR reads most Tamil signs:** ஈச்சங்குடி, தோட்டக்கலை, காவேரி, பாபநாசம், நெடுஞ்சாலைத்துறை exactly;
  others 1–2 letters off (தமிழ்நாத் ஆரசு for தமிழ்நாடு அரசு, தருச்சிரரப்பள்ளி for திருச்சிராப்பள்ளி).
- **The misses are near misses:** bus 21G board read as `பிரயடவு 21G தாமிபர்ம் ேுந்து நிலைம்`
  (பிராட்வே, தாம்பரம், பேருந்து நிலையம்), similarity 0.82. கிளியநல்லூர் came out as கிளியபறி்லர்லஹர் (0.64).
  A list of known place names and bus stops on the phone could correct these to the nearest real name.
- **Bus route numbers:** PaddleOCR found `21G` and `34-A`, but on bus 56 it read only the fleet number
  `ENI1566`, not the route. The same "which number is the route" problem the VLM has; detect-then-crop the
  route board is still needed.
- Speed: 0.6–2.6 s per full photo on the Mac CPU. On a phone it will be slower, but a cropped board is
  much smaller than a full photo.

## Decisions
1. **Tamil OCR engine = PaddleOCR PP-OCRv5 mobile** (detector + Tamil recogniser, ~12.5 MB). Tesseract is dropped.
   Next: export to ONNX / Paddle Lite and time it on the Samsung M31 and iPhone 12 (Phase 4).
2. **Correct OCR with a place-name list:** fuzzy-match OCR words against a list of Tamil Nadu / Puducherry
   place names and bus stops (Tamil + English), and speak the matched name. Only speak a match above a
   threshold; otherwise read the raw text and say it may be wrong.
3. **Crop before OCR** for bus boards (same detector as for the VLM).

## Limits
- Only 7 photos with Tamil; one photo = 14 %. Repeat on the own iPhone photos (task 1.10) and the Phase 2 data.
- Full photos, not crops; desktop CPU, not phone.
