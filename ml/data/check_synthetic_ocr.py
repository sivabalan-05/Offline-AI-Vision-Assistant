"""Check synthetic images with PaddleOCR: is the main word (place / sign) readable?

Run after make_synthetic.py:
    python ml/data/check_synthetic_ocr.py            # all images
    python ml/data/check_synthetic_ocr.py --limit 40 # quick look

Why:
  - It proves the Tamil text was drawn correctly (a broken font would make OCR fail everywhere).
  - It tags hard images. 'ocr=miss' does NOT mean a person can't read it (the phone OCR misses
    many real photos too), but a high miss rate for a style shows that style is too hard.

Writes data/synthetic/ocr_check.csv and adds 'ocr=ok' / 'ocr=miss' to the notes in labels.csv.
Uses the same OCR setup and closeness score (near >= 0.75) as ml/ocr/tamil_ocr_test.py.
"""

import argparse
import csv
import re
import sys
import time
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "ocr"))
from tamil_ocr_test import make_paddle, near_score, nfc  # noqa: E402

SYN_DIR = ROOT / "data" / "synthetic"
NEAR_OK = 0.75


def name_group(keywords):
    """The place/sign group of the keywords (for bus rows the route number group is dropped)."""
    return keywords.split(";")[-1].strip()


def read_part(paths):
    """Read one part of the images. Each worker process loads its own OCR model."""
    ocr = make_paddle()
    return [nfc(ocr(p)) for p in paths]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dir", type=Path, default=SYN_DIR)
    ap.add_argument("--limit", type=int, default=0, help="check only the first N images of each mode (0 = all)")
    ap.add_argument("--workers", type=int, default=3, help="OCR processes that run at the same time")
    args = ap.parse_args()

    labels_path = args.dir / "labels.csv"
    with open(labels_path, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    if args.limit:
        seen = defaultdict(int)
        todo = []
        for r in rows:
            seen[r["mode"]] += 1
            if seen[r["mode"]] <= args.limit:
                todo.append(r)
    else:
        todo = rows

    t0 = time.time()
    paths = [args.dir / r["image_path"] for r in todo]
    n = args.workers
    with ProcessPoolExecutor(n) as pool:  # worker k reads images k, k+n, k+2n, ...
        parts = list(pool.map(read_part, [paths[k::n] for k in range(n)]))
    print(f"OCR of {len(paths)} images took {time.time() - t0:.0f} s with {n} workers")

    results = []
    for i, r in enumerate(todo):
        text = parts[i % n][i // n]
        group = nfc(name_group(r["keywords"]))
        # English alternatives are compared lower-case, Tamil as-is.
        near = max(near_score(text, group), near_score(text.lower(), group.lower()))
        route_ok = ""
        if r["mode"] == "bus":
            route = r["keywords"].split(";")[0].strip()
            found = re.search(rf"(?<![a-z0-9]){re.escape(route)}(?![a-z0-9])", text.lower())
            route_ok = "yes" if found else "no"
        ok = near >= NEAR_OK
        results.append({"image_path": r["image_path"], "mode": r["mode"], "near": f"{near:.2f}",
                        "readable": "yes" if ok else "no", "route_found": route_ok, "ocr_text": text})
        r["notes"] = re.sub(r"; ocr=\w+", "", r["notes"]) + f"; ocr={'ok' if ok else 'miss'}"

    with open(args.dir / "ocr_check.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(results[0]))
        w.writeheader()
        w.writerows(results)
    with open(labels_path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)

    # Summary: readable share per mode, per style, and near vs far.
    notes = {r["image_path"]: r["notes"] for r in rows}
    table = defaultdict(lambda: [0, 0])
    for res in results:
        n = notes[res["image_path"]]
        style = re.search(r"style=(\w+)", n).group(1)
        far = float(re.search(r"size=([\d.]+)", n).group(1)) < 0.45
        for key in (res["mode"], f"{res['mode']} / {style}", f"{res['mode']} / {'far (small)' if far else 'near (large)'}"):
            table[key][0] += res["readable"] == "yes"
            table[key][1] += 1
    print(f"\nOCR-readable main word (near >= {NEAR_OK}), {len(results)} images:")
    for key in sorted(table):
        ok, n = table[key]
        print(f"  {key:26s} {ok:4d}/{n:<4d} {100 * ok / n:5.1f} %")
    bus = [r for r in results if r["mode"] == "bus"]
    if bus:
        print(f"  {'bus route number found':26s} {sum(r['route_found'] == 'yes' for r in bus):4d}/{len(bus)}")
    print(f"\nWrote {args.dir / 'ocr_check.csv'}; notes in labels.csv updated.")


if __name__ == "__main__":
    main()
