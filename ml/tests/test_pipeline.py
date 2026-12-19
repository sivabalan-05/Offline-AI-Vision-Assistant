"""End-to-end check of the baseline pipeline with the dummy model (no downloads).

Run from the project folder:
    python ml/tests/test_pipeline.py
It builds a tiny fake test set in a temp folder, runs make_labels -> run_baseline
(dummy backend) -> score, and checks the numbers.
"""

import csv
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
BASE = HERE.parent / "baseline"
PY = sys.executable


def run(*args):
    r = subprocess.run([PY, *map(str, args)], capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout, r.stderr)
        raise SystemExit(f"FAILED: {' '.join(map(str, args))}")
    return r.stdout


def main():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp) / "test_set"
        for mode, n in [("currency", 2), ("medicine", 1), ("bus", 1), ("text", 1), ("scene", 1)]:
            d = root / "images" / mode
            d.mkdir(parents=True)
            for i in range(n):
                Image.new("RGB", (2400, 1800), (120, 160, 90)).save(d / f"{mode}_{i}.jpg")

        run(BASE / "make_labels.py", "--root", root)
        labels = root / "labels.csv"
        rows = list(csv.DictReader(open(labels, encoding="utf-8")))
        assert len(rows) == 6, rows
        with Image.open(root / rows[0]["image_path"]) as im:
            assert max(im.size) <= 1600, im.size  # resized

        answers = {
            "currency_0.jpg": "500|five hundred; rupee",   # dummy says "500 rupees" -> correct
            "currency_1.jpg": "200; rupee",                # -> wrong
            "medicine_0.jpg": "650",                       # -> correct
            "bus_0.jpg": "23a",                            # -> correct
            "text_0.jpg": "welcome",                       # dummy says "no text" -> abstain
            "scene_0.jpg": "pole; left",                   # -> correct
        }
        for r in rows:
            r["keywords"] = answers[Path(r["image_path"]).name]
        with open(labels, "w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=rows[0].keys())
            w.writeheader()
            w.writerows(rows)

        # re-running make_labels must keep the filled-in keywords
        run(BASE / "make_labels.py", "--root", root)
        rows2 = list(csv.DictReader(open(labels, encoding="utf-8")))
        assert all(r["keywords"] for r in rows2), "make_labels lost the keywords"

        out = Path(tmp) / "dummy.csv"
        run(BASE / "run_baseline.py", "--labels", labels, "--backend", "dummy", "--model", "dummy", "--out", out)
        table = run(BASE / "score.py", out, "--md", Path(tmp) / "summary.md")
        print(table)
        all_row = [l for l in table.splitlines() if "**ALL**" in l][0]
        cells = [c.strip() for c in all_row.split("|")]
        assert cells[3] == "6", cells
        assert cells[4] == "66.7%", cells   # 4 of 6 correct
        assert cells[5] == "16.7%", cells   # 1 abstained
        assert cells[6] == "16.7%", cells   # 1 wrong

    # numbers must match whole numbers, not parts of longer numbers
    sys.path.insert(0, str(BASE))
    from score import is_correct
    assert is_correct("100 rupees", "100|one hundred")
    assert not is_correct("1000000000 rupees", "100|one hundred"), "100 matched inside 1000..."
    assert not is_correct("Route: 1566", "56; ennore|vallalar"), "56 matched inside 1566"
    assert is_correct("Route 21G to Tambaram", "21g; tambaram")
    assert is_correct("two scooters on the right", "scooter|bike")   # words still match plurals
    print("ALL CHECKS PASSED")


if __name__ == "__main__":
    main()
