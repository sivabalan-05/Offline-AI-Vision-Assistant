"""Correct OCR mistakes using the lists of known place names (data/place_names.csv, data/town_names.csv).

Idea: OCR often gets 1-2 letters wrong (தாமிபர்ம் for தாம்பரம்). We compare each group of 1-3
neighbouring OCR words with every name in the list and accept the most similar name, but only if:
  1. the similarity is at least THRESHOLD, and
  2. no other place is almost as similar (MARGIN). If two places fit, we say nothing, not a guess.
This is safe only if look-alike towns are in the lists too (Nellore and Vellore), so the second list is long.
Short words (under MIN_FUZZY letters) must match exactly: 'Nagar' is not 'T. Nagar', 'Kovil' is not 'Kovai'.
A score of SURE or more is spoken normally; THRESHOLD to SURE is spoken as 'maybe ..., please verify'.
The long list has stricter limits (TOWN_...).

Usage in code:   PlaceMatcher().find("பிரயடவு 21G தாமிபர்ம்")
Usage in shell:  python ml/ocr/place_match.py "பிரயடவு 21G தாமிபர்ம்"
"""

import csv
import difflib
import re
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLACES_CSV = ROOT / "data" / "place_names.csv"  # made by hand: main towns, bus stops, words like "Bus Stand"
TOWNS_CSV = ROOT / "data" / "town_names.csv"    # made by ml/data/make_town_names.py: all larger towns
SURE = 0.85            # hand-made list; both limits chosen on the synthetic images, see results/place_match_analysis.md
THRESHOLD = 0.80
TOWN_THRESHOLD = 0.90  # long list: a village that is in no list easily looks like one of 1,246 towns, so a near miss
TOWN_SURE = 1.0        # must be closer, and it is never more than a "maybe"
MARGIN = 0.05
MIN_FUZZY = 6
MAX_WORDS = 3


def clean(s):
    """Lower-case and keep only letters, vowel signs and digits, so 'T. Nagar' == 'tnagar'.
    Long and short u count as the same letter: the OCR reads every ninth ூ as ு (மேட்டுர் for மேட்டூர்)."""
    s = unicodedata.normalize("NFC", s).lower().replace("ூ", "ு")
    return "".join(ch for ch in s if unicodedata.category(ch)[0] in "LMN")


def is_tamil(s):
    return any("\u0b80" <= ch <= "\u0bff" for ch in s)


class PlaceMatcher:
    def __init__(self, threshold=THRESHOLD, margin=MARGIN, town_list=True):
        self.threshold, self.margin = threshold, margin
        self.names = []  # (cleaned spelling, place row)
        lists = [(PLACES_CSV, threshold, SURE), (TOWNS_CSV, TOWN_THRESHOLD, TOWN_SURE)]
        for path, maybe_from, sure_from in lists if town_list else lists[:1]:
            with open(path, newline="", encoding="utf-8") as f:
                for row in csv.DictReader(f):
                    row.update(maybe_from=maybe_from, sure_from=sure_from)
                    for name in [row["tamil"], row["english"], *row["alt_english"].split("|")]:
                        if clean(name):
                            self.names.append((clean(name), row))

    def best_place(self, span):
        """Best place for one piece of text: (score, row), or None if unsure."""
        best = {}  # best score of each place (a place has several spellings)
        compare = difflib.SequenceMatcher(None, "", span, autojunk=False)
        for name, row in self.names:
            if name == span:
                return 1.0, row
            if min(len(name), len(span)) < MIN_FUZZY:
                continue
            compare.set_seq1(name)
            too_low = self.threshold - self.margin  # can't win and can't make the winner unsure
            if compare.real_quick_ratio() < too_low or compare.quick_ratio() < too_low:
                continue  # these two are upper limits of the score and much faster
            score = compare.ratio()
            if score >= best.get(row["english"], (0, None))[0]:
                best[row["english"]] = (score, row)
        ranked = sorted(best.values(), key=lambda x: -x[0])
        if not ranked or ranked[0][0] < ranked[0][1]["maybe_from"]:
            return None
        if len(ranked) > 1 and ranked[0][0] - ranked[1][0] < self.margin:
            return None
        return ranked[0]

    def find(self, text):
        """All places in the OCR text, in reading order. Each OCR word is used at most once."""
        words = [w for w in re.split(r"[\s\-–:/|,]+", text) if clean(w)]
        candidates = []
        for start in range(len(words)):
            for n in range(1, MAX_WORDS + 1):
                if start + n > len(words):
                    break
                raw = " ".join(words[start:start + n])
                hit = self.best_place(clean(raw))
                if hit:
                    candidates.append((hit[0], len(clean(raw)), start, start + n, raw, hit[1]))
        candidates.sort(key=lambda c: (-c[0], -c[1]))  # best score first, then the longer text
        used, matches = set(), []
        for score, _, start, end, raw, row in candidates:
            if used.isdisjoint(range(start, end)):
                used.update(range(start, end))
                matches.append({"start": start, "ocr": raw, "tamil": row["tamil"], "english": row["english"],
                                "score": round(score, 2), "sure": score >= row["sure_from"], "from_tamil": is_tamil(raw)})
        return sorted(matches, key=lambda m: m["start"])


if __name__ == "__main__":
    for m in PlaceMatcher().find(" ".join(sys.argv[1:])):
        print(f"{m['ocr']}  ->  {m['tamil']} / {m['english']}  ({m['score']}, {'sure' if m['sure'] else 'maybe'})")
