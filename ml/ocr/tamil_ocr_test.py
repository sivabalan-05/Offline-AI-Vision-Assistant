"""Phase 2 check: can an offline OCR engine read the Tamil on our test photos?

The baseline showed that the SmolVLM2 models cannot read Tamil (their tokenizer
has no Tamil vocabulary). The plan is to read Tamil with OCR instead. This script
compares OCR engines that can run offline on a phone:

  tess_fast   Tesseract 5, tessdata_fast  tam+eng  (small, fast models)
  tess_best   Tesseract 5, tessdata_best  tam+eng  (bigger, more accurate models)
  paddle      PaddleOCR 3, PP-OCRv5 mobile detector + Tamil mobile recogniser

It runs on the 'text' and 'bus' photos and scores two things per photo:
  tamil_ok  the Tamil keyword was read (only the Tamil alternatives from labels.csv)
  any_ok    the full keyword rule from score.py (English alternatives count too)
  near      best similarity (0-1) between a Tamil keyword and any 1-3 words of the OCR text.
            >= 0.75 means "a few letters wrong": a list of known place names could fix it.

Usage:
    python ml/ocr/tamil_ocr_test.py [--engines tess_fast,tess_best,paddle]
        [--out results/ocr_tamil.csv] [--md results/ocr_tamil_summary.md]

Tesseract models go in models/tessdata_fast and models/tessdata_best (see docs/SETUP_MAC.md).
"""

from __future__ import annotations

import argparse
import csv
import difflib
import os
import subprocess
import sys
import time
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "baseline"))
from score import is_correct  # noqa: E402  (same keyword rule as the baseline)

TEST_DIR = ROOT / "data" / "test_set"
MODES = ("text", "bus")


def is_tamil(s: str) -> bool:
    """True if the string has any Tamil letter (Unicode block U+0B80-U+0BFF)."""
    return any("஀" <= ch <= "௿" for ch in s)


def tamil_keywords(keywords: str) -> str:
    """Keep only the Tamil alternatives of each group, e.g. 'காவேரி|kauveri' -> 'காவேரி'.

    Groups with no Tamil alternative (route numbers like '21g') are dropped.
    Returns '' if the photo has no Tamil keyword at all.
    """
    groups = []
    for g in keywords.split(";"):
        alts = [a.strip() for a in g.split("|") if is_tamil(a)]
        if alts:
            groups.append("|".join(alts))
    return "; ".join(groups)


def nfc(s: str) -> str:
    """Tamil vowel signs can be stored in two ways; NFC makes them compare equal."""
    return unicodedata.normalize("NFC", s)


def near_score(text: str, keywords: str) -> float:
    """How close the OCR text gets to the Tamil keyword, even if a letter or two is wrong.

    Compares each Tamil alternative with every run of 1-3 OCR words and keeps the best
    difflib ratio (1.0 = identical). For several groups, the weakest group counts.
    """
    words = text.split()
    spans = [" ".join(words[i:i + n]) for n in (1, 2, 3) for i in range(len(words))]
    best_per_group = []
    for g in keywords.split(";"):
        alts = [a.strip() for a in g.split("|") if a.strip()]
        best_per_group.append(max(
            (difflib.SequenceMatcher(None, a, sp).ratio() for a in alts for sp in spans),
            default=0.0))
    return min(best_per_group, default=0.0)


# ---------- OCR engines ----------

def make_tesseract(variant: str):
    tessdata = ROOT / "models" / f"tessdata_{variant}"
    if not (tessdata / "tam.traineddata").exists():
        sys.exit(f"Missing {tessdata}/tam.traineddata (see docs/SETUP_MAC.md)")

    def run(image: Path) -> str:
        # --psm 11 = "sparse text": find as much text as possible, in any layout (good for signs)
        cmd = ["tesseract", str(image), "stdout", "-l", "tam+eng",
               "--tessdata-dir", str(tessdata), "--psm", "11"]
        out = subprocess.run(cmd, capture_output=True, text=True, check=True).stdout
        return " ".join(out.split())

    return run


def make_paddle():
    os.environ.setdefault("PADDLE_PDX_DISABLE_MODEL_SOURCE_CHECK", "True")
    from paddleocr import PaddleOCR

    # Both model names must be given: when one is named, PaddleOCR ignores lang="ta".
    ocr = PaddleOCR(
        text_detection_model_name="PP-OCRv5_mobile_det",
        text_recognition_model_name="ta_PP-OCRv5_mobile_rec",
        use_doc_orientation_classify=False,
        use_doc_unwarping=False,
        use_textline_orientation=False,
    )

    def run(image: Path) -> str:
        texts = []
        for r in ocr.predict(str(image)):
            texts += [t for t in r["rec_texts"] if t.strip()]
        return " ".join(texts)

    return run


ENGINES = {
    "tess_fast": lambda: make_tesseract("fast"),
    "tess_best": lambda: make_tesseract("best"),
    "paddle": make_paddle,
}


# ---------- main ----------

def load_photos() -> list[dict]:
    with open(TEST_DIR / "labels.csv", newline="", encoding="utf-8") as f:
        return [r for r in csv.DictReader(f) if r["mode"] in MODES]


def summary_table(rows: list[dict], engines: list[str]) -> str:
    n_tamil = len({r["image_path"] for r in rows if r["tamil_ok"] != ""})
    n_all = len({r["image_path"] for r in rows})
    lines = [
        f"| Engine | Tamil keyword exact (of {n_tamil}) | Tamil near, >= 0.75 (of {n_tamil}) "
        f"| Any keyword (of {n_all}) | Avg s/photo (Mac CPU) |",
        "|---|---|---|---|---|",
    ]
    for e in engines:
        er = [r for r in rows if r["engine"] == e]
        t = sum(r["tamil_ok"] == "1" for r in er)
        a = sum(r["any_ok"] == "1" for r in er)
        nr = sum(r["near"] != "" and float(r["near"]) >= 0.75 for r in er)
        sec = sum(float(r["seconds"]) for r in er) / max(len(er), 1)
        lines.append(f"| {e} | {t} | {nr} | {a} | {sec:.2f} |")
    return "\n".join(lines)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--engines", default="tess_fast,tess_best,paddle")
    ap.add_argument("--out", default="results/ocr_tamil.csv")
    ap.add_argument("--md", default="", help="also write the summary table to this file")
    args = ap.parse_args()

    engines = [e.strip() for e in args.engines.split(",") if e.strip()]
    for e in engines:
        if e not in ENGINES:
            sys.exit(f"Unknown engine '{e}'. Choose from: {', '.join(ENGINES)}")

    photos = load_photos()
    rows = []
    for e in engines:
        run = ENGINES[e]()
        for p in photos:
            image = TEST_DIR / p["image_path"]
            start = time.perf_counter()
            text = nfc(run(image))
            seconds = time.perf_counter() - start
            tk = nfc(tamil_keywords(p["keywords"]))
            rows.append({
                "engine": e,
                "image_path": p["image_path"],
                "mode": p["mode"],
                "tamil_ok": "" if not tk else str(int(bool(is_correct(text, tk)))),
                "any_ok": str(int(bool(is_correct(text, nfc(p["keywords"]))))),
                "near": f"{near_score(text, tk):.2f}" if tk else "",
                "seconds": f"{seconds:.2f}",
                "text": text,
            })
            print(f"[{e}] {p['image_path']}: tamil_ok={rows[-1]['tamil_ok'] or '-'} "
                  f"any_ok={rows[-1]['any_ok']} near={rows[-1]['near'] or '-'} ({seconds:.1f}s) {text[:80]}")

    out = ROOT / args.out
    out.parent.mkdir(parents=True, exist_ok=True)
    with open(out, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)

    table = summary_table(rows, engines)
    print("\n" + table)
    if args.md:
        (ROOT / args.md).write_text(table + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
