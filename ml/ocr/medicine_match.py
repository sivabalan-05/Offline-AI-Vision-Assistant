"""Pick the medicine name out of the OCR text of a strip or box, with two lists (made by ml/data/make_medicine_names.py):
  data/medicine_ingredients.csv   what is inside, e.g. Loperamide
  data/medicine_brands.csv        the name on the front, e.g. Eldoper, and its ingredients

A wrong medicine name is worse than no name, so:
  1. Ingredient: a long name may have 1-2 wrong letters, but only if no other ingredient is as near.
     Prednisone and Prednisolone differ by two letters: if both fit, we say nothing.
  2. Words on strips that only look like a medicine are known too (NOT_MEDICINES): the colour tartrazine, misread
     as "Tertrazine", is two letters away from sertraline, a medicine against depression.
  3. Brand: every letter must be right, it must stand in one line, and its ingredients must be printed on the strip.
     "Apex" is a sleeping pill but also a company name: on a paracetamol strip it is left out.
  4. sure = True only if every ingredient was read without a wrong letter, or if the brand confirms it.
     Otherwise it is a "maybe": the box "Phenadone" is one letter away from the ingredient phenazone.
  5. A brand without any readable ingredient is a "maybe" too, and only if it has its own line.

Usage in code:   MedicineMatcher().find("Eldoper\\nLoperamide Capsules IP")
Usage in shell:  python ml/ocr/medicine_match.py "Eldoper Loperamide Capsules IP"
"""

import csv
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
INGREDIENTS_CSV = ROOT / "data" / "medicine_ingredients.csv"
BRANDS_CSV = ROOT / "data" / "medicine_brands.csv"
MAX_WORDS = 4   # longest name, counted in words
MIN_ALONE = 6   # a brand without its ingredient needs at least so many letters
METALS = {"Calcium", "Magnesium"}  # "Atorvastatin Calcium" is atorvastatin, not a calcium tablet
SEPARATORS = {"and", "with", "each", "contains", "equivalent", "to", "ip", "bp", "usp", "mg", "mcg", "g", "gm", "ml", "iu",
              "tablet", "tablets", "capsule", "capsules"}  # never part of an ingredient's name
FORMS = ("tablet", "tablets", "capsule", "capsules")  # "Rablet" is a brand, but alone it is rather a misread "tablet"
NOT_MEDICINES = ["tartrazine", "quinoline yellow", "quinoline", "titanium dioxide", "titanium", "ferric oxide",
                 "magnesium stearate", "calcium stearate", "zinc stearate", "lactose", "ethyl cellulose",
                 "analgesic", "biohexol"]  # colours, fillers, other words on strips and a company
IRON_OXIDE = re.compile(r"iron\s+ox\w*|\w*ox\w*\s+of\s+iron", re.I)  # a colour, not an iron tablet


def clean(s):
    """Lower-case letters and digits only, so 'P-650' == 'p650'."""
    return re.sub(r"[^a-z0-9]", "", s.lower())


def split_words(text):
    """'EldoPer-SP 10' -> ['Eldo', 'Per', 'SP', '10']"""
    return re.findall(r"[A-Z]?[a-z]+|[A-Z]+|\d+", text)


def zero_to_o(text):
    """A zero alone, between letters or before three letters is an o: 'Monocef-0', 'PARACETAM0L', '0floxacin'."""
    text = re.sub(r"(?<![\w.,/])0(?![\w.,/])", "O", text)
    return re.sub(r"(?:(?<=[A-Za-z]{2})|(?<![A-Za-z\d.])(?=0[A-Za-z]{3}))0(?=([A-Za-z]))",
                  lambda m: "O" if m[1].isupper() else "o", text)


def errors_allowed(length):
    """How many wrong letters we accept in a name of this length."""
    return 0 if length < 7 else 1 if length < 10 else 2


def distance(a, b, limit):
    """Letters to change, add or remove to get from a to b (Levenshtein). Stops when it is more than limit."""
    if abs(len(a) - len(b)) > limit:
        return limit + 1
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        diagonal, row[0] = row[0], i
        for j, y in enumerate(b, 1):
            diagonal, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, diagonal + (x != y))
        if min(row) > limit:
            return limit + 1
    return row[-1]


def pieces(s):
    return {s[i:i + 3] for i in range(len(s) - 2)}


def read_csv(path):
    with open(path, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


class MedicineMatcher:
    def __init__(self, ingredients_csv=INGREDIENTS_CSV, brands_csv=BRANDS_CSV):
        self.ingredients = {clean(n): "" for n in NOT_MEDICINES}  # cleaned spelling -> main name
        self.word_count = {clean(n): len(n.split()) for n in NOT_MEDICINES}
        self.exact = {}  # names with a number or a single letter -> their words
        self.index = defaultdict(list)  # 3-letter piece -> spellings, to compare only with similar names
        for row in read_csv(ingredients_csv):
            for name in [row["ingredient"], *row["other_names"].split("|")]:
                self.ingredients.setdefault(clean(name), row["ingredient"])
                self.word_count[clean(name)] = len(split_words(name))
                # Vitamin B2 / B12, Vitamin C / E: one letter makes another medicine, so these must be exact
                if re.search(r"\d|\b[A-Za-z]\b", name):
                    self.exact[clean(name)] = split_words(name.lower())
        self.ingredients.pop("", None)
        for key in self.ingredients:
            for piece in pieces(key) if key not in self.exact else ():
                self.index[piece].append(key)
        self.brands = {}  # cleaned brand -> (brand, [possible sets of ingredients])
        for row in read_csv(brands_csv):
            self.brands[clean(row["brand"])] = (row["brand"], [set(s.split("|")) for s in row["ingredients"].split(";")])

    def ingredient(self, words, one_line=True):
        """(ingredient, number of wrong letters) for these words, or None if unsure. The name of a colour is ""."""
        words = [w.lower() for w in words]
        span = "".join(words)
        if not one_line and len(words) != self.word_count.get(span, len(words)):
            return None  # "Folic" and "Acid" may stand on two lines, but two pieces of one word may not
        if span in self.ingredients:
            if span in self.exact and (self.exact[span] != words or not one_line):
                return None
            return self.ingredients[span], 0
        if not errors_allowed(len(span)) or not SEPARATORS.isdisjoint(words):
            return None
        shared = Counter(key for piece in pieces(span) for key in self.index[piece])
        near = {}  # ingredient -> (wrong letters, spelling)
        for key, count in shared.items():
            allowed = errors_allowed(min(len(span), len(key)))
            if count < 2 or not allowed:
                continue
            wrong = distance(span, key, allowed)
            if wrong <= allowed:
                near[self.ingredients[key]] = min((wrong, key), near.get(self.ingredients[key], (99, "")))
        ranked = sorted((wrong, key, name) for name, (wrong, key) in near.items())
        if not ranked or (len(ranked) > 1 and ranked[0][0] == ranked[1][0]):
            return None
        wrong, best, name = ranked[0]
        if not one_line and len(words) != self.word_count[best]:
            return None
        for key in shared:  # "Peracetam": Piracetam, or the start of a torn Paracetamol? Say nothing.
            if len(key) > len(span) and self.ingredients[key] != name and best not in key:
                if min(distance(span, key[:len(span)], wrong), distance(span, key[-len(span):], wrong)) <= wrong:
                    return None
        return name, wrong

    def find_ingredients(self, words, line_of, spans, brand_lines):
        """The names in the order on the strip, which words belong to them, and the names read without a wrong letter."""
        used, found, exact = {}, [], set()  # used: word number -> ingredient
        for start, end in spans:
            if not used.keys().isdisjoint(range(start, end)):
                continue
            hit = self.ingredient(words[start:end], line_of[start] == line_of[end - 1])
            if not hit:
                continue
            name, wrong = hit
            if wrong:
                if line_of[start] in brand_lines:
                    continue  # the line is a brand from the list: "Piozide M" is not a misread Pimozide
                # Do fewer words fit better? "Paracetamol I P" is Paracetamol, and "m Afloxacin" is Pefloxacin
                # with one wrong letter, but also Ofloxacin after a stray m: then we say nothing.
                inside = [self.ingredient(words[a:b]) for a, b in spans if start <= a and b <= end and b - a < end - start]
                better = {hit for hit in inside if hit and hit[1] < wrong}
                if better and name not in {n for n, _ in better}:
                    name = ""
                wrong = min((w for n, w in better if n == name), default=wrong)
            if not wrong:
                exact.add(name)
            used.update(dict.fromkeys(range(start, end), name))
            if name:
                found.append((start, name))
        names = [n for start, n in sorted(found) if not (n in METALS and used.get(start - 1, n) not in METALS)]
        names = list(dict.fromkeys(names))
        # A torn strip can show "citalopram" of "Escitalopram": keep only the longer name.
        return [n for n in names if not any(o != n and clean(o).endswith(clean(n)) for o in names)], used, exact

    def find(self, text):
        """{'brand': 'Eldoper', 'ingredients': ['Loperamide'], 'sure': True} for all OCR lines of one strip."""
        text = IRON_OXIDE.sub(" ", zero_to_o(text))
        lines = [split_words(line) for line in text.splitlines()]
        words = [w for line in lines for w in line]
        line_of = [i for i, line in enumerate(lines) for _ in line]  # word number -> line number
        spans = [(start, start + n) for start in range(len(words)) for n in range(1, MAX_WORDS + 1) if start + n <= len(words)]
        spans.sort(key=lambda s: -len("".join(words[s[0]:s[1]])))  # the longest names first
        line_names = ["".join(w.lower() for w in line if w.isalpha() and w.lower() not in SEPARATORS) for line in lines]
        brand_lines = {i for i, name in enumerate(line_names) if name in self.brands}
        names, used, exact = self.find_ingredients(words, line_of, spans, brand_lines)

        for start, end in spans if names else ():
            parts = [w.lower() for w in words[start:end]]
            span = "".join(parts)
            if span not in self.brands or line_of[start] != line_of[end - 1] or used.keys() >= set(range(start, end)):
                continue  # not a brand, not in one line, or only an ingredient's name
            brand, sets = self.brands[span]
            if len(parts) > 1 and min(map(len, parts)) < 3 and parts != split_words(brand.lower()):
                continue  # "Batch No. XP110" is not the brand "Nox P"
            # The list knows at most two ingredients. One of two on the strip means: another brand, or a torn name.
            for s in sets:
                if s <= set(names) and (len(s) > 1 or len(names) == 1):
                    return {"brand": brand, "ingredients": names, "sure": set(names) <= exact | s}
        if names:
            return {"brand": "", "ingredients": names, "sure": set(names) <= exact}

        alone = {line_names[i] for i in brand_lines if len(line_names[i]) >= MIN_ALONE}
        alone = {name for name in alone if min(distance(name, word, 1) for word in FORMS) > 1}
        if len(alone) != 1:
            return {"brand": "", "ingredients": [], "sure": False}
        brand, sets = self.brands[alone.pop()]
        for name, others in self.brands.values():  # "Monocef" can be all we read of "Monocef O"
            if name.startswith(brand + " "):
                sets = sets + others
        same = all(s == sets[0] for s in sets)
        return {"brand": brand, "ingredients": sorted(sets[0]) if same else [], "sure": False}


if __name__ == "__main__":
    print(MedicineMatcher().find(" ".join(sys.argv[1:])))
