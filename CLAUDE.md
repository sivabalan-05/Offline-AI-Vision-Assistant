# CLAUDE.md — Vision Assist

Context for Claude Code when working in this repository.

## Project
**Offline AI Vision Assistant for Visually Impaired People Using a Fine-Tuned Vision-Language Model.**
B.Tech IT final-year project (Sivabalan D, Manakula Vinayagar Institute of Technology, 2026–27).
A Flutter app (Android, iPhone, Windows) that helps blind users in India, fully offline. The screen is English only;
the voice speaks Tamil and English (must have), Malayalam and Hindi.

Modes: currency · bus route · medicine label · text (Tamil/English) · scene description
Extra modules: obstacle & hazard alert (depth estimation) · medicine reminder & verification.

Base paper: *Small yet Assistive: Spatially-Aware Post-Training for Low Vision* (Smol-VL-BLV,
arXiv:2609.28757, 2026). Compact 500M VLM, runs offline on Android but ~27 s/frame on a phone CPU,
not tuned for India or Tamil, no guided capture. Our upgrades: two-stage pipeline (tiny detector + on-demand VLM)
for speed, Indian-context QLoRA fine-tuning, Tamil voice, audio/vibration-guided auto-capture, safety
confidence check, hazard alerts, medicine reminders.

## Architecture decisions
| Area | Choice |
|---|---|
| VLM | SmolVLM2-256M, fine-tuned, on all phones (decided 2026-12-27: 26 of 50 real photos right, the 500M only 20) |
| Fine-tuning | QLoRA (PEFT) on Kaggle free GPU only; never train on the Mac |
| Phone runtime for VLM | llama.cpp (GGUF, 8-bit; 4-bit makes up expiry dates) — works on Android and iOS |
| Detector / depth | YOLO26n (nano) + Depth Anything V2 Small via LiteRT / ONNX Runtime / Core ML |
| App | Flutter (one codebase: Android, iOS, Windows). No Tamil letters on the screen |
| Voice | Device's own TTS, else our recorded clips (Tamil, Malayalam); offline. Texts: `app/lib/words.dart`, speech: `app/assets/speech/` |
| Reminders | Local notifications + SQLite |

## Hardware
- Dev machine: MacBook Air, Apple M4, 16 GB RAM (macOS)
- Test phones: iPhone 17 Pro (high-end), iPhone 12 (4 GB), Samsung Galaxy M31 (budget Android, Exynos 9611)
- Training: Kaggle free GPU

## Repository layout
- `docs/PLAN.md` — phases and task status (keep it updated)
- `docs/DESIGN_NOTES.md` — reasoning behind the design (guided capture, camera range, dataset strategy, modules, device tiers, safety). Read before changing architecture.
- `docs/SETUP_MAC.md` — install/run commands for the Mac
- `docs/DATA_COLLECTION_GUIDE.md` — test/training photo rules, labels.csv keyword format
- `ml/baseline/` — `make_labels.py`, `run_baseline.py` (backends: transformers / mlx / dummy), `score.py`, `prompts.py`
- `ml/tests/test_pipeline.py` — end-to-end self-test with the dummy backend (must print ALL CHECKS PASSED)
- `data/test_set/` — Phase 1 test photos + labels.csv (test only, never train on it)
- `results/` — model answers and score tables
- `app/` — Flutter app (Phase 4)

## Current status
Phase 1 done (Dec 2026): Python env = conda `vision-assist` (Python 3.11). Test set = 50 photos: 40 Wikimedia
Commons + 10 own iPhone medicine strips (`data/test_set/sources.csv`; photos not in git). Baselines: all models 18–24 %
(23–33 % on the first 30); analysis and decisions in `results/baseline_analysis.md` (Tamil via OCR, fine-tune 256M first,
medicine expiry only if OCR confirms). Waiting on Sivabalan: check the 10 strip labels. Do not ask for more photos: use open-licence web photos or generate them.
Phase 2 started: Tamil OCR test done (`results/ocr_tamil_analysis.md`): PaddleOCR PP-OCRv5 mobile chosen
(4/7 Tamil keywords exact vs 1/7 Tesseract); near misses to be fixed with a place-name list.
Phase 2 data is ready. Phase 3: both models are fine-tuned on Kaggle, the 256M is chosen; the bus board detector is trained too (22 of 48 test boards found) and Bus, Medicine (name and expiry date from OCR) Read (Tamil and English signs) and Around me (256M model, names things from a fixed list) are in the app's code, not yet tried on a phone.
Phase 5: the obstacle alert (Walk: depth model + YOLO26n, nothing trained) is in the app's code too; it misses steps and holes (`results/walk_summary.md`).
Phase 4: first app version in `app/`, with the glass look chosen by Sivabalan (2026-12-27); not yet built on a real device.
**Latest state and next steps: `docs/HANDOVER.md` (read it first).**

## Working rules
- Run `python ml/tests/test_pipeline.py` after changing anything in `ml/baseline/`.
- Keep the test set separate from training data.
- Large files (models, raw photos, GGUF) stay out of git (see .gitignore); only the four small models in `app/assets/models/` are in it.
- Sivabalan must be able to explain every part in the viva: explain changes simply, keep code readable.
- Update `docs/PLAN.md` status when a task is finished.
