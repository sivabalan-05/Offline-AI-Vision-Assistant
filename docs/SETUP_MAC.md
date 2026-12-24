# Setup on your Mac (M4, 16 GB)

All commands run in **Terminal**. The folder name has a space, so keep the quotes.

## 1. Go to the project folder

```bash
cd ~/Documents/claude/"vision assist"
```

## 2. Create a Python environment (once)

You already have Anaconda installed. Either option works; **Option A** is simplest.

**Option A — Python venv**
```bash
python3 --version              # should be 3.10, 3.11 or 3.12
python3 -m venv .venv
source .venv/bin/activate      # run this every time you open a new Terminal
pip install --upgrade pip
pip install -r ml/requirements.txt
```

**Option B — Conda**
```bash
conda create -n vision-assist python=3.11 -y
conda activate vision-assist   # run this every time you open a new Terminal
pip install -r ml/requirements.txt
```

Optional, faster on Apple Silicon:
```bash
pip install -r ml/requirements-mlx.txt
```

## 3. Self-test (no internet or model needed)

```bash
python ml/tests/test_pipeline.py
```
Expected last line: `ALL CHECKS PASSED`. If not, copy the whole output to Claude.

## 4. Add test photos

Put photos in these folders (iPhone `.HEIC` is fine, it gets converted):
```
data/test_set/images/currency/
data/test_set/images/medicine/
data/test_set/images/bus/
data/test_set/images/text/
data/test_set/images/scene/
```
Then:
```bash
python ml/baseline/make_labels.py
```
Open `data/test_set/labels.csv` (Numbers, Excel or VS Code) and fill in
`expected_answer` and `keywords` for each photo. Rules are in DATA_COLLECTION_GUIDE.md.

## 5. Run the base models and score them

The first run downloads the model from Hugging Face (about 1–2 GB, once).

```bash
# Main model (~500M parameters)
python ml/baseline/run_baseline.py --model HuggingFaceTB/SmolVLM2-500M-Video-Instruct \
    --out results/base_smolvlm2_500m.csv

# Smaller model for weak phones (~256M)
python ml/baseline/run_baseline.py --model HuggingFaceTB/SmolVLM2-256M-Video-Instruct \
    --out results/base_smolvlm2_256m.csv

# Base paper's released model (Smol-VL-BLV). If this id is not found on Hugging Face,
# open the paper's website (smol-vl-blv.github.io) and copy the model link from there.
python ml/baseline/run_baseline.py --model Rishabh3365/smolvlm2-blv-500m \
    --out results/base_paper_smolvlblv.csv

# Score all of them in one table
python ml/baseline/score.py results/base_*.csv --md results/baseline_summary.md
```

Tip: add `--limit 3` to any run_baseline command to try only 3 photos first.

**Faster MLX version (optional):** if an MLX copy of the model exists on Hugging Face
(search "SmolVLM2 mlx" on huggingface.co), run with `--backend mlx --model <that id>`.

## 6. Send back

Send Claude `results/baseline_summary.md` (or paste the table) and any error messages.

---

## 7. Tamil OCR test (Phase 2)

```bash
brew install tesseract
pip install -r ml/requirements-ocr.txt
mkdir -p models/tessdata_fast models/tessdata_best
for v in fast best; do for l in tam eng; do
  curl -L -o models/tessdata_$v/$l.traineddata https://github.com/tesseract-ocr/tessdata_$v/raw/main/$l.traineddata
done; done
python ml/ocr/tamil_ocr_test.py --md results/ocr_tamil_summary.md
```
PaddleOCR downloads its models (~12.5 MB) to `~/.paddlex/` on the first run.

## 8. Training data from videos and synthetic images (Phase 2)

```bash
conda install -n vision-assist -c conda-forge libraqm   # once: draws Tamil letters correctly
python ml/data/extract_frames.py        # videos in data/raw/videos/<mode>/ -> data/train_pool/
python ml/data/make_synthetic.py        # 300 bus boards + 300 signs -> data/synthetic/
python ml/data/check_synthetic_ocr.py   # PaddleOCR check of the synthetic images (~15 min)
```

## Later phases (install when we reach them, not now)

| Tool | When | How |
|---|---|---|
| Xcode | Phase 4 (iPhone app) | Mac App Store, then open once to finish setup |
| Flutter | Phase 4 | https://docs.flutter.dev/get-started/install/macos |
| Android Studio | Phase 4 (Samsung M31) | https://developer.android.com/studio |
| Kaggle account | Phase 3 (training on free GPU) | kaggle.com → sign up → verify phone number |

## Troubleshooting

| Problem | Fix |
|---|---|
| `command not found: python3` | Install Python from python.org or use the conda option |
| `No module named ...` | Activate the environment first (`source .venv/bin/activate`) |
| HEIC photos skipped | `pip install pillow-heif` |
| Very slow / MPS error | Add `--device cpu` to run_baseline.py |
| Model id not found | Copy the exact id from the model's Hugging Face page |
