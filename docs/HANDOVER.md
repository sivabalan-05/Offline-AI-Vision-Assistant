# Handover — Vision Assist (2026-12-24)

For the next session or model taking over. First read `CLAUDE.md` (project context and rules), then `docs/PLAN.md`
(task status) and `docs/DESIGN_NOTES.md` (why the design is the way it is).

## Where we are
- **Phase 1 is done.** Test set: 50 real photos (40 Wikimedia + 10 own medicine strips). Base models score 18–24 % (`results/baseline_analysis.md`).
- **Phase 2 (dataset) is in progress.**
  - Tamil OCR is chosen: PaddleOCR PP-OCRv5 mobile (`results/ocr_tamil_analysis.md`).
  - `data/place_names.csv` has 91 rows: TN/Puducherry towns, bus stops and stop words, in Tamil and English with spelling variants.
  - `ml/data/extract_frames.py` turns phone videos (`data/raw/videos/<mode>/`) into sharp, non-duplicate frames. They go to `data/train_pool/` with `frames.csv`.
    - The split into train and val is by video, with at most 20 frames per video.
    - `video_trims.csv` cuts out unwanted parts, such as faces.
    - One video so far: `scene/IMG_9754.MOV` (computer lab), which gave 20 frames; 16 are kept (faces blurred, 4 email-screen frames dropped) and labelled by AI.
  - `ml/data/make_synthetic.py` makes 600 images in `data/synthetic/` with exact labels in `labels.csv`.
    - 300 bus boards (LED, painted, printed) and 300 Tamil/English signs.
    - Augmentation: blur, low light, tilt, glare, finger.
    - All test-set keywords are held out, with 0 leaks checked.
    - Tamil drawing needs `libraqm`.

## Not committed yet
Modified: `.gitignore` (ignores `data/train_pool/images/` and `data/synthetic/images/`), `docs/PLAN.md`, `docs/SETUP_MAC.md` (section 8).
New: `AGENTS.md` (the same context for Codex), `data/place_names.csv`, `data/synthetic/labels.csv`, `data/train_pool/frames.csv`,
`data/train_pool/*.csv`, `data/public/labels_*.csv`, `data/splits/*.csv`, `ml/data/*.py`, `ml/ocr/real_words_test.py`, `results/ocr_real_words.csv`, `ml/ocr/place_match.py`, `ml/ocr/eval_place_match.py`,
`ml/tests/test_place_match.py`, `results/place_match_analysis.md`, `docs/HANDOVER.md`. Also modified: `CLAUDE.md`. The images themselves are ignored by git on purpose.
Suggested commit: "Phase 2: place-name list, video frame extractor, synthetic bus/sign images".

## Next steps (in order)
1. ✅ Done: synthetic OCR check (`results/place_match_analysis.md`).
2. ✅ Done: place-name matching, `ml/ocr/place_match.py`; evaluate with `ml/ocr/eval_place_match.py`.
3. ✅ Done: scene frames cleaned with `ml/data/clean_frames.py` (edits in `data/train_pool/privacy_edits.csv`) and 16 frames labelled.
   Original frames are in `data/raw/private_frames/`: never upload that folder or `data/raw/videos/`.
4. ✅ Done: public samples (315 rupee notes, 1901 Tamil words, 300 VizWiz) with `ml/data/fetch_public.py` → `data/public/labels_*.csv`. Real Tamil words: OCR 43 % exact, 65 % near.
5. ✅ Synthetic medicine strips (300) with `ml/data/make_medicine.py`; labels in `data/synthetic/labels_medicine.csv`. The 10 real strip photos are test only; their medicines are not used in the synthetic strips.
   ✅ 20 generated test images in `data/test_generated/` (`ml/data/make_test_generated.py`). Report them separately from the real test photos.
6. ✅ First split done: `ml/data/make_split.py` → `data/splits/train.csv` (2956 rows: 1263 VLM, 1693 OCR) and `val.csv` (454: 246 VLM, 208 OCR). VLM answers are English only. 
7. 🔄 Phase 3 code written: `ml/train/` (see PLAN). The private Kaggle dataset is uploaded and the
   Mac is logged in to Kaggle, but the account is too new to run notebooks. **Next:** retry the 16-photo check (command in PLAN), then the full run. Then unzip the result into `models/`
   and run `run_baseline.py` + `score.py` on `data/test_set/labels.csv`.

## Waiting on Sivabalan
- Kaggle account must be old enough (and phone-verified) to run notebooks.
- Check the 10 strip labels in `data/test_set/labels.csv` against the real strips (Chymury expiry year is unclear in the photo).
- Do not ask for more photos (they cannot take any). Use open-licence web photos or generated images.

## Rules to keep
- After changing `ml/baseline/`, run `python ml/tests/test_pipeline.py`. It must print ALL CHECKS PASSED.
- Never train on `data/test_set/`.
- Models, raw photos and GGUF files stay out of git.
- Keep code simple and explainable for the viva.
- Update `docs/PLAN.md` when a task is finished.
- Python env: `conda activate vision-assist` (Python 3.11).
