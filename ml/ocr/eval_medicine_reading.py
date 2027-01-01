"""How well does medicine mode read a photo, from the picture to the answer? Names and expiry dates are counted separately.

  strips      the 15 medicine photos of the test set (the name rules were changed after looking at them, see finetuned_summary.md)
  new strips  photos from Wikimedia Commons, listed in data/medicine_strips.csv
  drawn       80 drawn strips (ml/data/make_medicine.py), turned by 0, 1, 2 or 3 quarters, because a strip can lie in any direction

right = all we say is on the photo; wrong = it is not (dangerous); silent = it is there, but we do not say it; none = neither.
Writes results/medicine_reading.csv. Needs about three minutes.

Usage: python ml/ocr/eval_medicine_reading.py
"""

import csv
import random
from collections import Counter
from multiprocessing import Pool
from pathlib import Path

import numpy as np

from eval_medicine_match import judge
from expiry import dates
from medicine_match import ROOT, MedicineMatcher, read_csv
from read_medicine import LineFinder, LineReader, answer_from, open_photo, read_lines

OUT = ROOT / "results" / "medicine_reading.csv"
TEST, NEW, DRAWN = ROOT / "data/test_set/images/medicine", ROOT / "data/public/images/medicine", ROOT / "data/synthetic/images/medicine"
OTHER_NAMES = {"amoxicillin": "amoxycillin"}  # the same medicine, as our list spells it


def expiry_in(answer):
    """The expiry date in an expected answer such as "Name: ...; Expiry: 06/2027", or None."""
    found = dates(answer.split("xpiry")[-1]) if "xpiry" in answer else []
    return found[-1] if found else None


def photos():
    """(set, file, quarters to turn, names on it, expiry date on it)"""
    printed = {(r["set"], Path(r["photo"]).stem): r["printed"] for r in read_csv(ROOT / "results" / "medicine_match.csv")}
    labels = {Path(r["image_path"]).stem: r["expected_answer"] for r in read_csv(ROOT / "data/test_set/labels.csv")}
    rows = [("strips", f, 0, printed["strips", f.stem], expiry_in(labels[f.stem])) for f in sorted(TEST.glob("*.jpg"))]
    for r in read_csv(ROOT / "data" / "medicine_strips.csv"):
        year_month = tuple(map(int, r["expiry"].split("-"))) if r["expiry"] else None
        rows.append(("new strips", NEW / r["photo"], 0, r["printed"], year_month))
    drawn = read_csv(ROOT / "data/synthetic/labels_medicine.csv")
    random.Random(7).shuffle(drawn)
    for i, r in enumerate(drawn[:80]):
        name = r["expected_answer"].split(";")[0].removeprefix("Name: ").lower()
        names = "" if name == "not visible" else ";".join(OTHER_NAMES.get(n.strip(" )"), n.strip(" )")) for n in name.split("("))
        rows.append(("drawn", DRAWN / Path(r["image_path"]).name, i % 4, names, expiry_in(r["expected_answer"])))
    return rows


def start():
    global tools
    tools = LineFinder(threads=1), LineReader(threads=1), MedicineMatcher()


def check(row):
    kind, path, turn, printed, expiry = row
    finder, reader, matcher = tools
    lines = read_lines(finder, reader, np.rot90(open_photo(path), turn).copy())
    answer = answer_from(lines, matcher)
    said = answer["expiry"]
    date = ("none" if expiry is None else "silent") if said is None else "right" if said == expiry else "wrong"
    return {"set": kind, "photo": path.name, "turned": turn, "brand": answer["brand"], "ingredients": "; ".join(answer["ingredients"]),
            "sure": "yes" if answer["sure"] else "maybe" if answer["brand"] or answer["ingredients"] else "",
            "expiry": f"{said[0]}-{said[1]:02d}" if said else "", "name_result": judge(printed, answer), "expiry_result": date,
            "ocr_text": " / ".join(line.text for line in lines)}


def main():
    with Pool(4, start) as pool:
        rows = pool.map(check, photos(), chunksize=1)
    with open(OUT, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, rows[0].keys(), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    print("| Photos | | Right | Wrong | Silent | Not on the photo, not said |\n|---|---|---|---|---|---|")
    for kind in dict.fromkeys(r["set"] for r in rows):
        for part in ("name", "expiry"):
            c = Counter(r[f"{part}_result"] for r in rows if r["set"] == kind)
            print(f"| {kind} ({sum(c.values())}) | {part} | {c['right']} | {c['wrong']} | {c['silent']} | {c['none']} |")
    for r in rows:
        if "wrong" in (r["name_result"], r["expiry_result"]):
            print("WRONG", {k: v for k, v in r.items() if k != "ocr_text"}, r["ocr_text"][:300])


if __name__ == "__main__":
    main()
