"""How well does Read work from the photo to the spoken rows? Needs about a minute.

  new signs  36 photos from Wikimedia Commons (data/sign_photos.csv). The limits in read_text.py were chosen on these.
             Each spoken row is compared with what is printed:  exact / a letter wrong (similarity 0.8 or more) / wrong.
             Photos without a text in the column "printed" are left out: too much small print to check by eye.
  test signs 9 photos of data/test_set and 7 drawn ones of data/test_generated. Here only the main word counts (score.py).

Writes results/text_reading.csv. Usage: python ml/ocr/eval_text_reading.py
"""

import csv
import difflib
import sys
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "ml" / "ocr"), str(ROOT / "ml" / "baseline")]
from place_match import clean, is_tamil  # noqa: E402
from score import is_correct  # noqa: E402

LONGEST = 14  # words in one spoken row


def read_csv(path):
    with open(ROOT / path, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def start():
    """Each of the four processes loads the models once."""
    global finder, reader
    from read_text import LineFinder, LineReader
    finder, reader = LineFinder(threads=2), LineReader(threads=2)


def said(path):
    from read_text import open_photo, read_text
    return read_text(finder, reader, open_photo(path))


def likeness(row, printed):
    """How similar the row is to the most similar piece of the printed text, from 0 to 1."""
    row, best = clean(row), 0
    for part in printed.split("|"):
        words = [w for w in map(clean, part.replace("-", " ").split()) if w]
        for i in range(len(words)):
            for j in range(i + 1, min(len(words), i + LONGEST) + 1):
                piece = "".join(words[i:j])
                if abs(len(piece) - len(row)) <= 0.4 * max(len(piece), len(row)):
                    best = max(best, difflib.SequenceMatcher(None, piece, row, autojunk=False).ratio())
    return best


def main():
    photos = [("new signs", ROOT / "data/public/images/signs" / r["photo"], r["printed"]) for r in read_csv("data/sign_photos.csv")]
    for name, folder in (("test signs", "data/test_set"), ("drawn signs", "data/test_generated")):
        photos += [(name, ROOT / folder / r["image_path"], r["keywords"]) for r in read_csv(f"{folder}/labels.csv") if r["mode"] == "text"]
    with ProcessPoolExecutor(4, initializer=start) as pool:
        answers = list(pool.map(said, [path for _, path, _ in photos]))

    count, main_word = Counter(), Counter()
    with open(ROOT / "results/text_reading.csv", "w", newline="", encoding="utf-8") as f:
        out = csv.writer(f, lineterminator="\n")
        out.writerow(["set", "photo", "said", "some_not_clear", "result"])
        for (name, path, truth), (rows, missing) in zip(photos, answers):
            result = ""
            if name != "new signs":
                result = "right" if is_correct(" ".join(rows), truth) else "not said"
                main_word[name, result] += 1
            elif truth:
                kinds = []
                for row in rows:
                    like = likeness(row, truth)
                    kinds.append("exact" if like == 1 else "a letter wrong" if like >= 0.8 else "wrong")
                    count["Tamil" if is_tamil(row) else "English", kinds[-1]] += 1
                result = "; ".join(kinds)
                main_word[name, "something said" if rows else "nothing said"] += 1
            out.writerow([name, path.name, " | ".join(rows), "yes" if missing else "no", result])
    for (what, kind), n in sorted([*count.items(), *main_word.items()]):
        print(f"{what:12} {kind:16} {n}")


if __name__ == "__main__":
    main()
