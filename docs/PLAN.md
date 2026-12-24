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
  Checked on the Mac with 8 photos as plain LoRA; the 4-bit part needs an NVIDIA GPU, so it is first tested on Kaggle.
- ⬜ Run the notebook on Kaggle, then the 50-photo test on the Mac. Private dataset `sivabala05/vision-assist-train` is uploaded (2026-12-25).
  The run was refused: "Your account is too new to run notebooks". Retry with `kaggle kernels push -p data/kaggle/check --accelerator NvidiaTeslaT4`.
- Evaluate: base vs fine-tuned vs base-paper model, per mode.
- Export: merge LoRA → 4-bit GGUF (llama.cpp) for phones.
- ✅ Small fast classifier for currency: `ml/train/currency_classifier.py` (MobileNetV3-Small, 7 values + "none"). Trained on our two public
  note sets; the second (`labels_currency_old_new.csv`, 315 photos, old + new designs) was added on 2026-12-25 for this classifier only.
  Test photos: 11 of 12 right, 1 "not sure", 0 wrong (first version 7 / 5 / 0; VLMs 25–50 %). Validation: 73 of 91 right, 18 "not sure",
  0 wrong; 0 false alarms on 53 photos without a note. About 0.01 s on the Mac CPU → `results/currency_classifier.csv`.
- ✅ Phone version: `ml/train/export_currency.py` → `models/currency_mobilenet.onnx`, same answers as the original. ⬜ Time it on the phones.

## Phase 4 — Flutter app, core (Weeks 10–13) ⬜
- One Flutter codebase for Android (Samsung M31) and iPhone (17 Pro, 12).
- Live camera, tiny detector + quality check, beep/vibration guidance, auto-capture.
- Mode router, on-device VLM (llama.cpp), confidence/safety check, Tamil/English TTS.
- Triggers: voice, double-tap, volume button; TalkBack/VoiceOver support.
- Device-tier check: smaller VLM on weaker phones.

## Phase 5 — New modules (Weeks 14–16) ⬜
- **Obstacle & hazard alert:** detector + Depth Anything V2 (Small) → distance warnings, priority, no repeats.
- **Medicine reminder & verification:** voice scheduling, notifications, scan-and-match, expiry check, dose log.

## Phase 6 — Evaluation, report, demo (Weeks 17–20) ⬜
- Accuracy per mode, latency per device, accuracy vs distance, hazard warning range.
- Comparison table vs base paper (~27 s/frame on a phone CPU).
- Report chapters, slides, demo script, viva Q&A.

## Decisions so far
| Decision | Choice | Why |
|---|---|---|
| Base model | SmolVLM2 family (256M / 500M) | Small enough for phones; same family as base paper |
| Fine-tuning | QLoRA | Trains on free GPUs; standard, citable method |
| App framework | Flutter | One codebase for Android + iPhone |
| On-device VLM runtime | llama.cpp (GGUF) | Runs on both Android and iOS |
| Detector / depth | YOLO26n + Depth Anything V2 Small via LiteRT/ONNX/Core ML | Fast, runs on phone GPU/NPU. YOLO26n is about 2.4M parameters and needs no NMS step; it finds objects, it does not read text or describe scenes. Licence AGPL-3.0: keep our code open |
| Voice | Phone's built-in TTS (Tamil + English) | Offline, no extra model |
| Tamil reading | Offline Tamil OCR (PaddleOCR PP-OCRv5 mobile), not the VLM | SmolVLM2 tokenizer has no Tamil (~2 tokens/char); 0 Tamil words read in baseline |
| Fine-tuning order | 256M first, then 500M | 256M as accurate as 500M at base and ~30 % faster; device choice made after fine-tuning |
| Medicine expiry/strength | Speak only if OCR confirms | Every base model invented expiry dates |
| Tamil OCR correction | Fuzzy-match OCR words to a place-name / bus-stop list | PaddleOCR misses were 1–2 letters off (e.g. தாமிபர்ம் → தாம்பரம்) |
| Test-set source (Phase 1) | 40 Wikimedia Commons photos + 10 own iPhone medicine strips | Start without waiting for photos; open licences recorded |
