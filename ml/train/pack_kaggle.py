"""Pack the VLM training data and code into one zip for a PRIVATE Kaggle dataset.

Usage: python ml/train/pack_kaggle.py    ->  data/kaggle/vision-assist-train.zip

Only rows with use=vlm are packed (the Tamil word crops are for the OCR model).
Test photos are never packed: the final test runs on the Mac, so Kaggle cannot train on them by mistake.
"""

import csv
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA, OUT = ROOT / "data", ROOT / "data" / "kaggle"
CODE = ["ml/train/finetune.py", "ml/baseline/prompts.py", "ml/baseline/backends.py",
        "ml/baseline/run_baseline.py", "ml/baseline/score.py"]
ALLOWED = ("public/images/", "synthetic/images/", "train_pool/images/")


def main():
    pack = OUT / "pack"
    if pack.exists():
        shutil.rmtree(pack)  # only copies made by this script
    pack.mkdir(parents=True)
    for name in ("train", "val"):
        with open(DATA / "splits" / f"{name}.csv", newline="", encoding="utf-8") as f:
            rows = [r for r in csv.DictReader(f) if r["use"] == "vlm"]
        for r in rows:
            if not r["image_path"].startswith(ALLOWED):
                raise SystemExit(f"Not a training photo: {r['image_path']}")
            target = pack / r["image_path"]
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(DATA / r["image_path"], target)
        with open(pack / f"{name}.csv", "w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=list(rows[0]))
            w.writeheader()
            w.writerows(rows)
        print(f"{name}: {len(rows)} photos")
    for path in CODE:
        shutil.copy(ROOT / path, pack)
    zip_path = shutil.make_archive(str(OUT / "vision-assist-train"), "zip", pack)
    print(f"{zip_path}  ({Path(zip_path).stat().st_size / 1e6:.0f} MB)")


if __name__ == "__main__":
    main()
