"""Join all training data and split it into train (85 %) and validation (15 %).

Photos that look alike must stay on the same side, or validation scores would be too good. So we split groups:
  rupee notes   neighbours in the original photo order (often the same note): the last 15 % of each value
  Tamil words   all words cut from the same photo
  video frames  all frames of one video
  medicines     all strips of the same medicine
  others        each image is its own group
The column 'use' says which model the row is for: 'ocr' (Tamil word crops) or 'vlm' (everything else).
The VLM cannot read Tamil (PaddleOCR does that), so its answers are made English only here. The label
files keep the full Tamil text, because the OCR checks need it.
Synthetic boards that OCR could not read (ocr=miss) are left out: they would teach the VLM to guess.
It stops if a test photo (real or generated) is found in the data (same file content),
or if a medicine in the real test photos is also in the synthetic strips.

Usage: python ml/data/make_split.py    ->  data/splits/train.csv, data/splits/val.csv
"""

import csv
import hashlib
import re
from collections import Counter, defaultdict
from pathlib import Path

DATA = Path(__file__).resolve().parents[2] / "data"
SOURCES = {"notes": "public/labels_currency.csv", "words": "public/labels_text.csv",
           "vizwiz": "public/labels_scene.csv", "synthetic": "synthetic/labels.csv",
           "medicine": "synthetic/labels_medicine.csv", "video": "train_pool/frames.csv"}
FIELDS = ["image_path", "mode", "question", "expected_answer", "keywords", "notes", "source", "use"]
VAL_SHARE = 0.15
TAMIL = re.compile(r"[\u0B80-\u0BFF]")


def file_hash(path):
    return hashlib.md5(path.read_bytes()).hexdigest()


def in_val(group):
    """Same group name -> always the same answer, about 15 % of groups say yes."""
    return int(hashlib.md5(group.encode()).hexdigest(), 16) % 100 < VAL_SHARE * 100


def english_only(row):
    """Remove Tamil from a VLM answer. If the board has no English at all, the honest answer is not a name."""
    if row["mode"] == "bus":
        answer = re.sub(r" \([^)]*\)$", "", row["expected_answer"])  # drop "(Tamil name)"
        keywords = row["keywords"]
        if "tamil_only" in row["notes"]:
            answer = answer.split("; ")[0] + "; Destination: not visible"
            keywords = keywords.split(";")[0] + "; destination: not visible"
    elif "tamil_only" in row["notes"]:
        answer, keywords = "Tamil text", "tamil text"  # tells the app to use the OCR
    else:
        answer = " / ".join(t for t in row["expected_answer"].split(" / ") if not TAMIL.search(t))
        keywords = row["keywords"]
    groups = [[w for w in g.split("|") if not TAMIL.search(w)] for g in keywords.split(";")]
    row["expected_answer"], row["keywords"] = answer, ";".join("|".join(g) for g in groups)


def main():
    test_photos = {file_hash(p) for name in ("test_set", "test_generated")
                   for p in (DATA / name / "images").rglob("*") if p.is_file()}
    with open(DATA / "test_set" / "labels.csv", newline="", encoding="utf-8") as f:
        test_medicines = " ".join(r["expected_answer"].lower() for r in csv.DictReader(f) if r["mode"] == "medicine")
    train, val = [], []
    for source, csv_name in SOURCES.items():
        with open(DATA / csv_name, newline="", encoding="utf-8") as f:
            rows = list(csv.DictReader(f))
        rows = [r for r in rows if "ocr=miss" not in r["notes"]]
        by_value = defaultdict(list)
        for r in rows:
            by_value[r["expected_answer"]].append(r["image_path"])
        for r in rows:
            path = (DATA / csv_name).parent / r["image_path"]
            if file_hash(path) in test_photos:
                raise SystemExit(f"Test photo found in the training data: {path}")
            if source == "notes":
                same = by_value[r["expected_answer"]]
                to_val = same.index(r["image_path"]) >= len(same) * (1 - VAL_SHARE)
            elif source == "words":
                to_val = in_val("photo" + re.search(r"photo=(\w+)", r["notes"]).group(1))
            elif source == "medicine":
                medicine = re.search(r"medicine=([^;]+)", r["notes"]).group(1)
                if medicine.lower() in test_medicines:
                    raise SystemExit(f"{medicine} is in a real test photo; replace it in make_medicine.py")
                to_val = in_val(medicine)
            elif source == "video":
                to_val = in_val(r["source_video"])
            else:
                to_val = in_val(r["image_path"])
            row = {k: r.get(k, "") for k in FIELDS}
            row.update(image_path=path.relative_to(DATA).as_posix(), source=source,
                       use="ocr" if source == "words" else "vlm")
            if row["use"] == "vlm" and TAMIL.search(row["expected_answer"] + row["keywords"]):
                english_only(row)
            (val if to_val else train).append(row)

    (DATA / "splits").mkdir(exist_ok=True)
    for name, rows in (("train", train), ("val", val)):
        with open(DATA / "splits" / f"{name}.csv", "w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=FIELDS)
            w.writeheader()
            w.writerows(rows)
        print(f"{name}: {len(rows)} rows ", dict(Counter(f"{r['source']}/{r['mode']}" for r in rows)))


if __name__ == "__main__":
    main()
