"""How well does the Tamil recogniser read real word photos (IndicSTR12-Tamil)?

The words are already cut out, so this tests only the reading step, not finding the text.
  exact  every letter is right
  near   similarity >= 0.75 (a few letters wrong)
Run after: python ml/data/fetch_public.py --parts text
Usage:     python ml/ocr/real_words_test.py [--out results/ocr_real_words.csv]
"""

import argparse
import csv
import difflib
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "ocr"))
from place_match import clean, is_tamil  # noqa: E402

DATA = ROOT / "data" / "public"


def read_part(paths):
    """Read one part of the words. Each worker process loads its own OCR model."""
    os.environ.setdefault("PADDLE_PDX_DISABLE_MODEL_SOURCE_CHECK", "True")
    from paddleocr import TextRecognition

    model = TextRecognition(model_name="ta_PP-OCRv5_mobile_rec")
    return [r["rec_text"] for r in model.predict(paths, batch_size=16)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=Path, default=ROOT / "results" / "ocr_real_words.csv")
    ap.add_argument("--workers", type=int, default=3)
    args = ap.parse_args()
    with open(DATA / "labels_text.csv", newline="", encoding="utf-8") as f:
        rows = [r for r in csv.DictReader(f) if is_tamil(r["expected_answer"])]
    paths = [str(DATA / r["image_path"]) for r in rows]
    size = -(-len(paths) // args.workers)  # words per worker, rounded up
    start = time.time()
    with ProcessPoolExecutor(args.workers) as pool:
        parts = pool.map(read_part, [paths[i:i + size] for i in range(0, len(paths), size)])
        texts = [t for part in parts for t in part]
    seconds = time.time() - start

    out = []
    for r, text in zip(rows, texts, strict=True):
        score = difflib.SequenceMatcher(None, clean(r["expected_answer"]), clean(text), autojunk=False).ratio()
        out.append({"image_path": r["image_path"], "true_text": r["expected_answer"], "ocr_text": text,
                    "score": f"{score:.2f}"})
    with open(args.out, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(out[0]))
        w.writeheader()
        w.writerows(out)
    n = len(out)
    exact = sum(clean(r["true_text"]) == clean(r["ocr_text"]) for r in out)
    near = sum(float(r["score"]) >= 0.75 for r in out)
    print(f"{n} real Tamil words: exact {exact} ({100 * exact / n:.0f} %), near {near} ({100 * near / n:.0f} %), "
          f"took {seconds:.0f} s with {args.workers} workers")


if __name__ == "__main__":
    main()
