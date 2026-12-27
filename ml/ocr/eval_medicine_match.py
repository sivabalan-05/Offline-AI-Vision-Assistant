"""How often does the medicine list give the right name? Uses OCR text that is already saved (OCR is not run again).

results/medicine_match.csv has one row per photo:
  set       strips = the 15 medicine photos of the test set, packs = 20 phone photos of boxes (Egypt),
            names = 58 cut-out brand names from pharmacies in India: some rules were changed after this first test.
            new strips (33, Wikimedia Commons), new packs (24), new names (58): fetched after that, for a fair test
  printed   the names on the photo, read by eye before the matcher ran: "Dolopar; Paracetamol; Caffeine",
            other spellings with "|", empty if no name is visible
  ocr_text  the OCR lines, separated by " / "
This script fills in the other columns:
  result    right  = every name we say is printed on the photo
            wrong  = a name we say is not on the photo (dangerous)
            silent = a name is printed, but we say none
            none   = no name is printed and we say none (correct)

Usage: python ml/ocr/eval_medicine_match.py
"""

import csv
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "ocr"))
from medicine_match import MedicineMatcher, clean  # noqa: E402

RESULTS = ROOT / "results" / "medicine_match.csv"


def no_strength(brand):
    """'Tryptomer 25mg' -> 'tryptomer': the matcher leaves the strength out of a brand name."""
    return clean(re.sub(r"\d+\s*(mg|mcg|g|ml|%)?", "", brand.lower()))


def judge(printed, answer):
    names = [n for n in re.split(r"[;|]", printed) if n.strip()]
    brand, ingredients = answer["brand"], answer["ingredients"]
    if not brand and not ingredients:
        return "silent" if names else "none"
    right = not brand or no_strength(brand) in map(no_strength, names)
    if answer["sure"] or not brand:  # a "maybe" brand brings its ingredients from the list, not from the photo
        right = right and {clean(i) for i in ingredients} <= {clean(n) for n in names}
    return "right" if right else "wrong"


def main():
    with open(RESULTS, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    matcher = MedicineMatcher()
    counts = {}
    for r in rows:
        answer = matcher.find(r["ocr_text"].replace(" / ", "\n"))
        r["brand"], r["ingredients"] = answer["brand"], "; ".join(answer["ingredients"])
        r["sure"] = "yes" if answer["sure"] else "maybe" if answer["brand"] or answer["ingredients"] else ""
        r["result"] = judge(r["printed"], answer)
        counts.setdefault(r["set"], Counter())[r["result"]] += 1
        print(f"{r['set']:11}{r['photo'][:28]:29}{r['result']:8}{r['sure']:7}{r['brand'] or '-':16}{r['ingredients'] or '-'}")

    print("\n| Photos | Right | Wrong | Silent | No name printed, none said |\n|---|---|---|---|---|")
    for name, c in counts.items():
        print(f"| {name} ({sum(c.values())}) | {c['right']} | {c['wrong']} | {c['silent']} | {c['none']} |")
    with open(RESULTS, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=["set", "photo", "printed", "brand", "ingredients", "sure", "result", "ocr_text"],
                           lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


if __name__ == "__main__":
    main()
