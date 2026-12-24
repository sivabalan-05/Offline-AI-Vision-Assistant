"""Correct OCR mistakes using the list of known place names (data/place_names.csv).

Idea: OCR often gets 1-2 letters wrong (தாமிபர்ம் for தாம்பரம்). We compare each group of 1-3
neighbouring OCR words with every name in the list and accept the most similar name, but only if:
  1. the similarity is at least THRESHOLD, and
  2. no other place is almost as similar (MARGIN). If two places fit, we say nothing, not a guess.
Short words (under MIN_FUZZY letters) must match exactly: 'Nagar' is not 'T. Nagar', 'Kovil' is not 'Kovai'.
A score of SURE or more is spoken normally; THRESHOLD to SURE is spoken as 'maybe ..., please verify'.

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
PLACES_CSV = ROOT / "data" / "place_names.csv"
SURE = 0.85        # both limits chosen on the synthetic images, see results/place_match_analysis.md
THRESHOLD = 0.80
MARGIN = 0.05
MIN_FUZZY = 6
MAX_WORDS = 3


def clean(s):
    """Lower-case and keep only letters, vowel signs and digits, so 'T. Nagar' == 'tnagar'."""
    s = unicodedata.normalize("NFC", s).lower()
    return "".join(ch for ch in s if unicodedata.category(ch)[0] in "LMN")


def is_tamil(s):
    return any("\u0b80" <= ch <= "\u0bff" for ch in s)


class PlaceMatcher:
    def __init__(self, csv_path=PLACES_CSV, threshold=THRESHOLD, margin=MARGIN):
        self.threshold, self.margin = threshold, margin
        self.names = []  # (cleaned spelling, place row)
        with open(csv_path, newline="", encoding="utf-8") as f:
            for row in csv.DictReader(f):
                for name in [row["tamil"], row["english"], *row["alt_english"].split("|")]:
                    if clean(name):
                        self.names.append((clean(name), row))

    def best_place(self, span):
        """Best place for one piece of text: (score, row), or None if unsure."""
        best = {}  # best score of each place (a place has several spellings)
        for name, row in self.names:
            if name == span:
                return 1.0, row
            if min(len(name), len(span)) < MIN_FUZZY:
                continue
            score = difflib.SequenceMatcher(None, name, span, autojunk=False).ratio()
            if score >= best.get(row["english"], (0, None))[0]:
                best[row["english"]] = (score, row)
        ranked = sorted(best.values(), key=lambda x: -x[0])
        if not ranked or ranked[0][0] < self.threshold:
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
                                "score": round(score, 2), "sure": score >= SURE, "from_tamil": is_tamil(raw)})
        return sorted(matches, key=lambda m: m["start"])


if __name__ == "__main__":
    for m in PlaceMatcher().find(" ".join(sys.argv[1:])):
        print(f"{m['ocr']}  ->  {m['tamil']} / {m['english']}  ({m['score']}, {'sure' if m['sure'] else 'maybe'})")
