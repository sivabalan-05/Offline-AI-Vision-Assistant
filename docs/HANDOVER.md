# Handover — Vision Assist (2027-01-02)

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

## In git
Everything up to 2026-12-27 is committed. Models, photos and the Kaggle packs are ignored by git on purpose.
One exception (Sivabalan, 2026-12-27 and 2026-12-28): the four small models in `app/assets/models/` (rupee notes, bus board, two text readers),
so that the GitHub builds can read money and buses. The repo is public, licence AGPL-3.0 (`LICENSE`; parts by others: README).
The first look of the app ("Paving") is kept in commit `6d20ae2`.

## Next steps (in order)
1. ✅ Done: synthetic OCR check (`results/place_match_analysis.md`).
2. ✅ Done: place-name matching, `ml/ocr/place_match.py`; evaluate with `ml/ocr/eval_place_match.py`.
3. ✅ Done: scene frames cleaned with `ml/data/clean_frames.py` (edits in `data/train_pool/privacy_edits.csv`) and 16 frames labelled.
   Original frames are in `data/raw/private_frames/`: never upload that folder or `data/raw/videos/`.
4. ✅ Done: public samples (315 rupee notes, 1901 Tamil words, 300 VizWiz) with `ml/data/fetch_public.py` → `data/public/labels_*.csv`. Real Tamil words: OCR 43 % exact, 65 % near.
5. ✅ Synthetic medicine strips (300) with `ml/data/make_medicine.py`; labels in `data/synthetic/labels_medicine.csv`. The 10 real strip photos are test only; their medicines are not used in the synthetic strips.
   ✅ 20 generated test images in `data/test_generated/` (`ml/data/make_test_generated.py`). Report them separately from the real test photos.
6. ✅ First split done: `ml/data/make_split.py` → `data/splits/train.csv` (2956 rows: 1263 VLM, 1693 OCR) and `val.csv` (454: 246 VLM, 208 OCR). VLM answers are English only. 
7. 🔄 Phase 3 code written: `ml/train/` (see PLAN). The private Kaggle dataset is uploaded, the
   Mac is logged in to Kaggle, and the 16-photo check passed there (2026-12-25). The full 256M run is done too: validation 31.5 % → 70.0 %
   (`results/val_summary.md`), 50-photo test 24 % → 52 % (`results/finetuned_summary.md`), model in `models/ft_smolvlm2_256m/merged`.
   The 500M run is done as well: validation 40.4 % → 80.3 %, but only 40 % on the 50 real photos. So the 256M model is used on all phones (decided 2026-12-27).
   Cutting out the board or label first (marked by hand) helps on real photos: 4 → 9 of 22 right, but it also gives more wrong expiry dates.
   OCR read the same photos: expiry dates 4 right and 0 wrong, and the medicine name on 12 of 13 strips, both better than the model.
   ✅ Medicine names (2026-12-26): `ml/ocr/medicine_match.py` picks the name out of the OCR text, with lists from `ml/data/make_medicine_names.py`.
   On 115 new photos: 62 right, 1 wrong, 38 without a name (`python ml/ocr/eval_medicine_match.py`). A date should need an OCR score of 0.9.
   ✅ Bus board detector, second Kaggle run (2026-12-27): 22 of 48 test boards found (first run 8). Model: `models/bus_board_yolo26n.onnx` (640 px,
   in git only as `app/assets/models/bus_board_yolo26n.onnx`). With it and two safety rules (2026-12-28) the
   reading of 33 test photos gives 1 wrong route number and 1 wrong place; from the whole photo it was 19 and 7 (table in PLAN).
   ✅ Bus works in the app's code (2026-12-28, `app/README.md`). The builds have the models. **Next:** try it on the M31.
   ✅ Medicine works in the app's code (2027-01-01): name and expiry date from OCR (`ml/ocr/read_medicine.py`, `app/lib/read/medicine/`). **Next:** try it
   on the M31.
   ✅ Read works in the app's code too (2027-01-01): Tamil and English signs (`ml/ocr/read_text.py`, `app/lib/read/text/`). 
   ✅ Around me works in the app's code too (2027-01-01, `app/lib/read/scene/`). **Next:** try all modes on the M31.
   ✅ The obstacle alert (Walk) is in the app's code (2027-01-02, `app/lib/walk/`, `ml/walk/`, `results/walk_summary.md`). Its two models are not in git:
   `python ml/walk/export_walk.py` makes them, and the builds look for them in the release `walk-models-1`.
   ✅ The 256M model is converted for phones (8-bit GGUF, see PLAN). It runs in the app with llama.cpp.

8. 🔄 Phase 4 started: first version of the app in `app/` (read `app/README.md`). The screen is English only, the voice speaks four
   languages, and there is code for Android, iPhone and Windows. 124 tests pass and the Android and Windows apps build on GitHub (2027-01-01), but it was never run on a real device.
   The glass look is built in (2026-12-27, `app/lib/design/`, `app/shaders/`). **Next:** try it on the Samsung M31 (the branch is pushed since 2026-12-27; every push that changes `app/` starts the builds).

## Waiting on Sivabalan
- Check the 10 strip labels in `data/test_set/labels.csv` against the real strips (Chymury expiry year is unclear in the photo).
- Do not ask for more photos (they cannot take any). Use open-licence web photos or generated images.

## Rules to keep
- **Never train a model on the Mac**, not even a small one: it overloaded it (2026-12-25). Kaggle only. Ask before other heavy jobs there.
- After changing `ml/baseline/`, run `python ml/tests/test_pipeline.py`. It must print ALL CHECKS PASSED.
  After changing the medicine matcher or its lists: `python ml/tests/test_medicine_match.py`, then `python ml/ocr/export_medicine.py`.
  After changing the date rule or the reading of strips: `python ml/tests/test_medicine_reading.py`.
  After changing how signs are read: `python ml/tests/test_text_reading.py`.
  After changing how Walk finds obstacles: `python ml/tests/test_walk.py`. The checks with the real models: see `app/tool/serve_models.py`.
- Never train on `data/test_set/`.
- Models, raw photos and GGUF files stay out of git (one exception: the four small models of the app).
- Keep code simple and explainable for the viva.
- Update `docs/PLAN.md` when a task is finished.
- Python env: `conda activate vision-assist` (Python 3.11).
