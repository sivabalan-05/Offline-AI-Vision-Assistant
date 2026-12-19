"""Prepare the test set: convert iPhone photos and create/update labels.csv.

1. Put photos into data/test_set/images/<mode>/ where <mode> is one of:
   currency, medicine, bus, text, scene
2. Run:  python ml/baseline/make_labels.py
3. Open data/test_set/labels.csv and fill in 'expected_answer' and 'keywords'.

What it does:
  - Converts iPhone .HEIC photos to .jpg (needs the pillow-heif package).
  - Shrinks very large photos to at most 1600 px on the long side (faster tests).
  - Adds a row for every new image to labels.csv. Rows you already filled in are kept.
"""

from __future__ import annotations

import argparse
import csv
from pathlib import Path

from PIL import Image, ImageOps

MODES = ("currency", "medicine", "bus", "text", "scene")
FIELDS = ["image_path", "mode", "question", "expected_answer", "keywords", "notes"]
IMG_EXT = {".jpg", ".jpeg", ".png", ".webp"}
HEIC_EXT = {".heic", ".heif"}
MAX_SIDE = 1600


def open_heic_support() -> bool:
    try:
        from pillow_heif import register_heif_opener
        register_heif_opener()
        return True
    except ImportError:
        return False


def prepare_image(path: Path, heic_ok: bool) -> Path | None:
    """Return the .jpg path to use for this file (converting/shrinking if needed)."""
    ext = path.suffix.lower()
    if ext in HEIC_EXT:
        if not heic_ok:
            print(f"  ! {path.name}: HEIC photo but pillow-heif is not installed. Run: pip install pillow-heif")
            return None
        target = path.with_suffix(".jpg")
        if not target.exists():
            with Image.open(path) as im:
                im = ImageOps.exif_transpose(im).convert("RGB")
                im.thumbnail((MAX_SIDE, MAX_SIDE))
                im.save(target, quality=90)
            print(f"  converted {path.name} -> {target.name}")
        return target
    if ext in IMG_EXT:
        with Image.open(path) as im:
            if max(im.size) > MAX_SIDE:
                im = ImageOps.exif_transpose(im).convert("RGB")
                im.thumbnail((MAX_SIDE, MAX_SIDE))
                im.save(path, quality=90)
                print(f"  resized {path.name}")
        return path
    return None


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default="data/test_set", help="Folder containing images/ and labels.csv")
    args = ap.parse_args()

    root = Path(args.root)
    images_dir = root / "images"
    labels_path = root / "labels.csv"
    heic_ok = open_heic_support()

    existing: dict[str, dict] = {}
    if labels_path.exists():
        with open(labels_path, newline="", encoding="utf-8") as f:
            for r in csv.DictReader(f):
                existing[r["image_path"]] = r

    rows, added = [], 0
    for mode in MODES:
        folder = images_dir / mode
        folder.mkdir(parents=True, exist_ok=True)
        files = sorted(p for p in folder.iterdir() if p.is_file() and not p.name.startswith("."))
        heic_with_jpg = {p.with_suffix(".jpg") for p in files if p.suffix.lower() in HEIC_EXT}
        for p in files:
            if p.suffix.lower() in IMG_EXT and p in heic_with_jpg:
                continue  # the jpg made from a HEIC; handled with its HEIC
            use = prepare_image(p, heic_ok)
            if use is None:
                continue
            rel = use.relative_to(root).as_posix()
            if rel in existing:
                rows.append(existing.pop(rel))
            else:
                rows.append({"image_path": rel, "mode": mode, "question": "",
                             "expected_answer": "", "keywords": "", "notes": ""})
                added += 1

    # keep any manual rows whose images live elsewhere
    rows.extend(existing.values())

    with open(labels_path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=FIELDS, extrasaction="ignore")
        w.writeheader()
        w.writerows(rows)

    empty = sum(1 for r in rows if not (r.get("keywords") or "").strip())
    print(f"\n{labels_path}: {len(rows)} images ({added} new). {empty} still need keywords.")
    if empty:
        print("Fill in 'expected_answer' and 'keywords' for those rows (see docs/DATA_COLLECTION_GUIDE.md).")


if __name__ == "__main__":
    main()
