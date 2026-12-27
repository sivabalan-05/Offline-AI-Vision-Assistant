"""Make the two lists that ml/ocr/medicine_match.py uses.

Source: Indian Medicine Dataset (253,973 medicines sold in India), github.com/junioralive/Indian-Medicine-Dataset,
MIT License (c) 2024 JuniorAlive. The licence text is saved next to the lists. Vitamins and other products that need
no prescription are mostly missing there (e.g. Becosules, Shelcal), so for those only the ingredient can be named.

Steps:
  1. ingredients: the names before the "(500mg)" in the two composition columns, plus other spellings (OTHER_NAMES),
  2. brands: the name without form and strength, "Eldoper 2mg Capsule" -> "Eldoper". The number stays if the name is
     short ("Pan 40"), an ordinary word ("Calm 10") or a company name ("Apex 0.5"): alone it would match other text.
     Left out: names of one or two letters ("P 500" is also a piece of "I.P. 500 mg"), and pieces of an ingredient's
     name ("Telmis", "Statin"): on a torn strip they can be all that is left of Telmisartan or Atorvastatin.

Run:     python ml/data/make_medicine_names.py      (downloads 32 MB once, then 5 seconds)
Output:  data/medicine_ingredients.csv, data/medicine_brands.csv, data/medicine_LICENSE.txt
"""

import csv
import re
import sys
import urllib.request
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "ocr"))
from medicine_match import BRANDS_CSV, INGREDIENTS_CSV, MAX_WORDS, NOT_MEDICINES, clean, split_words  # noqa: E402

SOURCE = "https://raw.githubusercontent.com/junioralive/Indian-Medicine-Dataset/7c06a889dc949d3b6a9be28c448f4aa1e7a2848f/"
RAW = ROOT / "data" / "raw" / "medicine_list" / "indian_medicine_data.csv"
LICENCE = ROOT / "data" / "medicine_LICENSE.txt"
ENGLISH_WORDS = Path("/usr/share/dict/words")  # part of macOS

OTHER_NAMES = {  # name we speak: other names for the same thing on strips
    "Paracetamol": "Acetaminophen|Paracetamol/Acetaminophen", "Aspirin": "Acetylsalicylic Acid",
    "Vitamin B1": "Thiamine|Thiamine Nitrate|Thiamine Mononitrate|Thiamine Hydrochloride", "Vitamin B2": "Riboflavin",
    "Vitamin B3": "Niacinamide|Nicotinamide", "Vitamin B6": "Pyridoxine|Pyridoxine Hydrochloride",
    "Vitamin B12": "Cyanocobalamin", "Vitamin C": "Ascorbic Acid", "Vitamin D3": "Cholecalciferol|Vitamin D",
    "Vitamin E": "Tocopherol|Tocopheryl Acetate|Tocoferol", "Vitamin A": "Retinol|Retinyl Palmitate",
    "Methylcobalamin": "Mecobalamin|Methylcobalamin/Mecobalamin", "Folic Acid": "Vitamin B9", "Nicotinic Acid": "Niacin",
    "Clavulanic Acid": "Potassium Clavulanate|Clavulanate Potassium", "Iron": "Elemental Iron", "Zinc": "Elemental Zinc",
    "Metoprolol": "Metoprolol Succinate|Metoprolol Tartrate", "Fluticasone": "Fluticasone Propionate|Fluticasone Furoate",
    "Lidocaine": "Lignocaine", "Salbutamol": "Albuterol", "Levosalbutamol": "Levalbuterol", "Furosemide": "Frusemide",
    "Adrenaline": "Epinephrine", "Norepinephrine": "Noradrenaline", "Thyroxine": "Levothyroxine|Thyroxine Sodium",
    "Nitroglycerin": "Glyceryl Trinitrate", "Metamizole": "Analgin|Dipyrone", "Phenobarbitone": "Phenobarbital",
    "Trihexyphenidyl": "Benzhexol", "Glibenclamide": "Glyburide", "Rifampicin": "Rifampin", "Dicyclomine": "Dicycloverine",
    "Ursodeoxycholic Acid": "Ursodiol|Ursodeoxycholic Acid/Ursodiol", "Serratiopeptidase": "Serrapeptase",
    "Trypsin Chymotrypsin": "Trypsin-Chymotrypsin|Chymotrypsin", "Sodium Valproate": "Valproate", "L-Ornithine L-Aspartate": "Ornithine",
    "Glucosamine": "Glucosamine Sulfate|Glucosamine Sulphate|Glucosamine Sulfate Potassium Chloride",
    "Vitamin B Complex": "",  # on strips, but not in the source
}
NOT_NAMES = """Adapting Electrolyte Solutions|Alcohol|Antacids With Anti Spasmodics|Benzyl Alcohol|Bile constituents
Butyl Alcohol|Capsaicin Based Rubefacients|Cardioplegia|Cetyl Alcohol|Chlorocresol|Gastroprokinetics Plain
Gelatin Solutions|Gonadotrophins Including Other Ovulation Stimulants|Gynaecological Products|HUMAN PREMIX
Hydrochloride|Invert Sugar|Lactose|Lanolin|Liver Fraction 2 Derived From Fresh Liver 01|Low Dextrans|Meningococcal|Nitric oxide
ORAL CORTICOSTEROIDS, PLAIN|Beta-Cyclodextrin|Disodium edetate|Oxychloro Complex|Phenyl Mercuric Nitrate|Stabilized Oxychloro
Oxytocics And Prostaglandin E1 E2 And Products For Cervical Dilatation|Propyl paraben
Saline|Sodium Metabisulphite|Sorbitol Solution|Sterile Water|Thiomersal|Trimethoprim Combinations|Vaccine|Vitamin B
""".strip().replace("\n", "|").split("|")  # salts, preservatives and group names in the source, not medicines
SALT = re.compile(r"acetate|acetonide|axetil|bromide|decanoate|diethylamine|erbumine|etabonate|etexilate|gluconate|"
                  r"hydrobromide|maleate|medoxomil|mesylate|oxalate|pamoate|phosphate|proxetil|sodium|succinate|sul(ph|f)ate|"
                  r"tosilate", re.I)
STRIP_WORDS = {"usp", "lic", "pack", "exp", "mfg", "mfd", "mrp", "per", "pin", "box", "lot"}  # "U.S.P. 650 mg"
METALS = {"Aluminium", "Ammonium", "Calcium", "Chromium", "Ferrous", "Magnesium", "Potassium"}  # here the salt matters
FORM = re.compile(r"\b(tablets?|tab|capsules?|cap|softgels?|syrup|suspension|solution|drops?|injection|cream|ointment|gel|"
                  r"lotion|soap|shampoo|powder|spray|inhaler|kit|sachets?|granules|infusion|vaccine|respules?|rotacaps?|"
                  r"expectorant|suppository|liquid|wash|oil|paste|patch|lozenges?|oral|ophthalmic|vaginal|nasal|topical|"
                  r"dry|soft|eye|ear|mouth|dusting)\b", re.I)
UNIT = r"(mg|mcg|gm|g|iu|miu|ml|%|k|au|units?|lac|lakh|million|w/w|w/v|billion|meq|mmol)?(?![A-Za-z\d])"
STRENGTH = re.compile(rf"(?<![A-Za-z\d.])\d[\d.,]*\s*{UNIT}(\s*/\s*[\d.,]+\s*{UNIT})*", re.I)


def download():
    if not RAW.exists():
        RAW.parent.mkdir(parents=True, exist_ok=True)
        urllib.request.urlretrieve(SOURCE + "DATA/indian_medicine_data.csv", RAW)
    if not LICENCE.exists():
        urllib.request.urlretrieve(SOURCE + "LICENSE", LICENCE)


def compositions(row):
    """'Amoxycillin  (500mg) ' -> 'Amoxycillin', for both columns."""
    names = [" ".join(re.sub(r"\(.*", "", row[k] or "").split()) for k in ("short_composition1", "short_composition2")]
    return [re.sub(r" IP$", "", n) for n in names if n and n not in NOT_NAMES]


def make_ingredients(rows):
    """Main names with their other spellings: {'Aspirin': ['Acetylsalicylic Acid'], ...}."""
    others = {main: names.split("|") for main, names in OTHER_NAMES.items()}
    known = {clean(n) for main, names in others.items() for n in [main, *names]}
    names = sorted({n for row in rows for n in compositions(row)}, key=lambda n: (len(n.split()), n))
    first_words = Counter(n.split()[0] for n in names)
    for name in names:  # the shortest first, so "Domperidone" comes before "Domperidone Maleate"
        if clean(name) in known:
            continue
        known.add(clean(name))
        first, *rest = name.split()
        with_salt = len(rest) == 1 and SALT.fullmatch(rest[0]) and len(first) >= 7 and first not in METALS
        if with_salt and (first in others or first_words[first] == 1):
            others.setdefault(first, []).append(name)  # "Escitalopram Oxalate" is escitalopram
            known.add(clean(first))
        else:
            others[name] = []
    return others


def brand_name(full, ordinary):
    """Name without form and strength, or None if it can't be told apart from other text."""
    full = FORM.split(re.sub(r"\(.*?\)", " ", full), maxsplit=1)[0]
    name = " ".join(re.sub(r"[^\w\s]", " ", STRENGTH.sub(" ", full)).split())
    if len(clean(name)) < 4 or clean(name) in ordinary:
        number = re.search(r"(?<![A-Za-z\d.])\d[\d.]*", full)
        return f"{name} {number[0]}" if name and number else None
    return name


def main():
    download()
    with open(RAW, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    ingredients = make_ingredients(rows)
    main_name = {clean(n): main for main, names in ingredients.items() for n in [main, *names]}
    ordinary = {w.strip().lower() for w in open(ENGLISH_WORDS, encoding="utf-8")} | {"gastro"}  # "Gastro-resistant"
    for row in rows:
        firm = re.findall(r"[a-z]+", row["manufacturer_name"].lower())
        ordinary.update(firm, map("".join, zip(firm, firm[1:])))
    whole = {clean(part) for name in [*NOT_MEDICINES, *ingredients, *sum(ingredients.values(), [])]
             for part in [name, *name.split()]}
    torn = {piece for key in whole for i in range(1, len(key)) for piece in (key[:i], key[i:])}

    brands = defaultdict(lambda: ["", set()])  # cleaned name -> [name, possible sets of ingredients]
    for row in rows:
        name, inside = brand_name(row["name"], ordinary), sorted({main_name[clean(n)] for n in compositions(row)})
        letters = re.sub(r"\d", "", clean(name or ""))
        if len(letters) < 3 or letters in STRIP_WORDS or not inside or len(split_words(name)) > MAX_WORDS:
            continue
        if clean(name) in torn or any(len(w) > 4 and clean(w) in main_name for w in [name, *name.split()]):
            continue  # "Genericart Atorvastatin": the ingredient says it already
        entry = brands[clean(name)]
        entry[0] = entry[0] or (name.title() if name.isupper() and len(name) > 4 else name)
        entry[1].add("|".join(inside))

    with open(INGREDIENTS_CSV, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["ingredient", "other_names"])
        w.writerows([name, "|".join(names)] for name, names in sorted(ingredients.items()))
    with open(BRANDS_CSV, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["brand", "ingredients"])
        w.writerows([name, ";".join(sorted(sets))] for _, (name, sets) in sorted(brands.items()))
    print(f"{len(ingredients)} ingredients, {len(brands)} brands from {len(rows)} medicines")


if __name__ == "__main__":
    main()
