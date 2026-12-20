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
| 1.7 | 30 test photos, fill labels.csv (from Wikimedia Commons, open licences; list in `data/test_set/sources.csv`). Own iPhone photos still to add | Claude | ✅ |
| 1.8 | Run base models (256M, 500M, base paper) and score → `results/baseline_summary.md` | Claude | ✅ |
| 1.9 | Analyse failures, decide model size and dataset focus → `results/baseline_analysis.md` | Claude | ✅ |
| 1.10 | Add ~20 own iPhone photos (imperfect, like a blind user) to the test set | Sivabalan | ⬜ |

**Output of Phase 1:** a "before fine-tuning" accuracy and latency table, used in the report.
Result: all base models 23–33 % on 30 photos; none reads Tamil or bus route numbers (see `results/baseline_analysis.md`).

## Phase 2 — Dataset (Weeks 3–6) ⬜
- Priority order (from baseline): Tamil text → bus route boards → medicine strips (incl. no visible expiry) → rupee notes → scenes.
- ✅ Test offline Tamil OCR (PaddleOCR Tamil, Tesseract `tam`) on the Tamil test photos → `results/ocr_tamil_analysis.md`. PaddleOCR mobile wins (4/7 exact, 5/7 near; Tesseract 1/7).
- Make a list of Tamil Nadu / Puducherry place names and bus stops (Tamil + English) to correct OCR near misses.
- Collection guidelines per category; augmentation (blur, low light, tilt, crop, finger occlusion).
- Download public datasets (Indian currency, Tamil scene text, VizWiz) and convert to one format.
- Auto-label photos with a cloud vision model → Sivabalan verifies and corrects.
- Train / validation / test split with no overlap.

## Phase 3 — Fine-tuning (Weeks 7–9) ⬜
- QLoRA notebook for Kaggle (free GPU) + MLX LoRA script for the Mac. Fine-tune 256M first, then 500M on the same data.
- Evaluate: base vs fine-tuned vs base-paper model, per mode.
- Export: merge LoRA → 4-bit GGUF (llama.cpp) for phones.
- Small fast classifier for currency (instant answers even on the M31).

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
| Detector / depth | YOLO + Depth Anything V2 Small via LiteRT/ONNX/Core ML | Fast, runs on phone GPU/NPU |
| Voice | Phone's built-in TTS (Tamil + English) | Offline, no extra model |
| Tamil reading | Offline Tamil OCR (PaddleOCR PP-OCRv5 mobile), not the VLM | SmolVLM2 tokenizer has no Tamil (~2 tokens/char); 0 Tamil words read in baseline |
| Fine-tuning order | 256M first, then 500M | 256M as accurate as 500M at base and ~30 % faster; device choice made after fine-tuning |
| Medicine expiry/strength | Speak only if OCR confirms | Every base model invented expiry dates |
| Tamil OCR correction | Fuzzy-match OCR words to a place-name / bus-stop list | PaddleOCR misses were 1–2 letters off (e.g. தாமிபர்ம் → தாம்பரம்) |
| Test-set source (Phase 1) | 30 Wikimedia Commons photos + own iPhone photos later | Start without waiting for photos; open licences recorded |
