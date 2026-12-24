"""Remove private things from the scene frames: blur faces, drop frames with private screens.

Reads data/train_pool/privacy_edits.csv (one row per box, in pixels; action = blur or drop).
Originals are moved to data/raw/private_frames/ (ignored by git, never uploaded), so nothing is lost
and running this script again starts from the originals, not from an already blurred image.

Usage: python ml/data/clean_frames.py     (run it again after extract_frames.py --force)
"""

import csv
import shutil
from pathlib import Path

import cv2

ROOT = Path(__file__).resolve().parents[2]
POOL = ROOT / "data" / "train_pool"
ORIGINALS = ROOT / "data" / "raw" / "private_frames"


def main():
    with open(POOL / "privacy_edits.csv", newline="", encoding="utf-8") as f:
        edits = list(csv.DictReader(f))
    ORIGINALS.mkdir(parents=True, exist_ok=True)
    dropped = set()
    for name in sorted({e["image"] for e in edits}):
        frame, original = POOL / "images" / "scene" / name, ORIGINALS / name
        if not original.exists():
            shutil.copy2(frame, original)
        mine = [e for e in edits if e["image"] == name]
        if any(e["action"] == "drop" for e in mine):
            frame.unlink(missing_ok=True)
            dropped.add(name)
            continue
        img = cv2.imread(str(original))
        for e in mine:
            x0, y0, x1, y1 = (int(e[k]) for k in ("x0", "y0", "x1", "y1"))
            box = img[y0:y1, x0:x1]
            small = cv2.resize(box, (max(1, (x1 - x0) // 16), max(1, (y1 - y0) // 16)), interpolation=cv2.INTER_AREA)
            img[y0:y1, x0:x1] = cv2.resize(small, (x1 - x0, y1 - y0), interpolation=cv2.INTER_LINEAR)
        cv2.imwrite(str(frame), img, [cv2.IMWRITE_JPEG_QUALITY, 92])

    with open(POOL / "frames.csv", newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    keep = [r for r in rows if Path(r["image_path"]).name not in dropped]
    with open(POOL / "frames.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(keep)
    print(f"{len(dropped)} frames dropped, {len({e['image'] for e in edits}) - len(dropped)} blurred, {len(keep)} left")


if __name__ == "__main__":
    main()
