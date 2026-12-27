"""Self-test for ml/ocr/medicine_match.py. Run: python ml/tests/test_medicine_match.py

Uses a tiny list written here, so the test stays the same when the real lists change.
"""

import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ocr"))
from medicine_match import MedicineMatcher  # noqa: E402

INGREDIENTS = """ingredient,other_names
Paracetamol,Acetaminophen
Loperamide,
Aceclofenac,
Citalopram,
Escitalopram,
Prednisone,
Prednisolone,
Iron,
Calcium,
Magnesium,
Benazepril,
Vitamin B2,Riboflavin
Vitamin B12,Cyanocobalamin
Vitamin C,Ascorbic Acid
"""
BRANDS = """brand,ingredients
Eldoper,Loperamide
Tanadol,Aceclofenac
Tanadol SP,Aceclofenac|Paracetamol
Kelvimax,Escitalopram
Pax 650,Paracetamol
Nox P,Paracetamol
Loperamide,Loperamide
Dorvex,Paracetamol;Aceclofenac|Paracetamol
"""
folder = Path(tempfile.mkdtemp())
(folder / "i.csv").write_text(INGREDIENTS, encoding="utf-8")
(folder / "b.csv").write_text(BRANDS, encoding="utf-8")
m = MedicineMatcher(folder / "i.csv", folder / "b.csv")


def check(text, brand, ingredients, sure, why):
    got = m.find(text)
    assert (got["brand"], got["ingredients"], got["sure"]) == (brand, ingredients, sure), f"{why}: {got}"


# Ingredients
check("Each tablet contains: Paracetamol I.P. 500 mg", "", ["Paracetamol"], True, "exact ingredient")
check("PARACETAM0L TABLETS", "", ["Paracetamol"], True, "one wrong letter is corrected")
check("Acetaminophen", "", ["Paracetamol"], True, "other name gives the main name")
check("Prednisolone Tablets", "", ["Prednisolone"], True, "look-alike names are not mixed up")
check("Prednisolne", "", [], False, "fits two look-alike medicines: say nothing")
check("Enazapril", "", [], False, "two wrong letters are too many in a short name")
check("Escitalopram Tablets\ncitalopram Tabl", "", ["Escitalopram"], True, "torn piece of a longer name")
check("Vitamin B12", "", ["Vitamin B12"], True, "names with a number")
check("Vitamin B1", "", [], False, "a name with a number must match exactly")
check("Vitamin E", "", [], False, "one letter makes another vitamin")
check("Iron and Folic", "", ["Iron"], True, "short name must be exact")
check("Colour: Iron Oxide Red, Oxide of Iron", "", [], False, "iron oxide is only a colour")

check("Paracetamol Magnesium", "", ["Paracetamol"], True, "a metal after a medicine is only its salt")
check("Calcium, Magnesium and Iron", "", ["Calcium", "Magnesium", "Iron"], True, "metals next to each other all count")

# Brands
check("Eldoper\nLoperamide Hydrochloride", "Eldoper", ["Loperamide"], True, "brand and ingredient agree")
check("Eldoper\nParacetamol", "", ["Paracetamol"], True, "brand does not fit the ingredient: leave it out")
check("ELDOPER", "Eldoper", ["Loperamide"], False, "brand alone is only a maybe")
check("Tanadol-SP\nAceclofenac, Paracetamol", "Tanadol SP", ["Aceclofenac", "Paracetamol"], True, "longest brand wins")
check("Pax-650\nParacetamol Tablets", "Pax 650", ["Paracetamol"], True, "short brand with its number")
check("Pax 500\nParacetamol Tablets", "", ["Paracetamol"], True, "another number is another name")
check("Kelvimax\nEscitalopram\ncitalopram", "Kelvimax", ["Escitalopram"], True, "brand with a torn repeat")
check("Dorvex", "Dorvex", [], False, "brand sold with different ingredients: do not guess them")

check("Loperamide Capsules", "", ["Loperamide"], True, "the ingredient's own name is not a brand too")
check("NOX P", "", [], False, "a short brand alone could be any text")
check("Eldoper\nTanadol-SP", "", [], False, "two brands without an ingredient: which one is it?")

# Nothing to find
check("ASHOK LEYLAND 2388\nKeep out of reach of children", "", [], False, "unrelated words")
check("Batch No. XP110\nParacetamol", "", ["Paracetamol"], True, "No + XP is not the brand Nox P")
check("Nox-P\nParacetamol", "Nox P", ["Paracetamol"], True, "the real Nox P")
check("EldoPer\nLoperamide", "Eldoper", ["Loperamide"], True, "a capital letter inside the brand")
check("", "", [], False, "empty text")

# The real lists (made by ml/data/make_medicine_names.py)
m = MedicineMatcher()
check("CETIRIZINE DIHYDROCHLORIDE 10 MG", "", ["Cetirizine"], True, "a salt is not a medicine")
check("Chlorocresol IP (as preservative)", "", [], False, "a preservative is not a medicine")
check("Manufactured by Apex Laboratories\nParacetamol Tablets IP", "", ["Paracetamol"], True, "Apex is a company here")
check("Health Care\nParacetamol Tablets IP", "", ["Paracetamol"], True, "Care is an ordinary word here")
check("AUGMENTIN\nAmoxycillin and Potassium Clavulanate", "Augmentin", ["Amoxycillin", "Clavulanic Acid"], True, "well-known brand")
check("Escitalopram Tablets IP 10 mg\ncitalopram Tab", "", ["Escitalopram"], True, "short name of Escitalopram Oxalate")
check("Escitalopram Oxalate IP", "", ["Escitalopram"], True, "with its salt")
check("Isosorbide", "", [], False, "two medicines start with Isosorbide")
check("Pantoprazole Gastro-resistant Tablets IP", "", ["Pantoprazole"], True, "Gastro is an ordinary word here")
check("Calcium Leucovorin Tablets IP", "", ["Calcium Leucovorin"], True, "an ingredient is not a brand too")
check("Levocetirizine Tablets IP\nM.L. 5/ZC/AP/2013", "", ["Levocetirizine"], True, "licence number is not the brand L 5")
check("Manufactured by: Altena Healthcare", "", [], False, "a company is not the brand Alten A")
check("Ibuprofen Tablets IP\nprofen Tablets", "", ["Ibuprofen"], True, "torn piece is not the brand Profen")
check("Cefixime and Ofloxacin Tablets IP", "", ["Cefixime", "Ofloxacin"], True, "and + Ofloxacin is not Enrofloxacin")
check("Cefixime m Afloxacin", "", ["Cefixime"], True, "Ofloxacin or Pefloxacin? say nothing about the second")
check("Colours: Tertrazine & Sunset Yellow", "", [], False, "a misread colour (tartrazine) is not Sertraline")
check("Colour: Tilanium Dioxide, Fetric Oxide", "", [], False, "titanium dioxide and ferric oxide are colours")
check("Talc, Magnesium Stearate", "", [], False, "filler, not a magnesium tablet")
check("Peracetam", "", [], False, "misread start of Paracetamol, not Piracetam")
check("floxacin Tablets", "", [], False, "torn end of many names")
check("Appropriate overages of vitamina added", "", [], False, "misread vitamins is not vitamin A")
check("PARACETAM0L and LEV0CETIRIZINE", "", ["Paracetamol", "Levocetirizine"], True, "0 inside a word is an o")
check("Paracetamol Tablets I.P. 650 mg", "", ["Paracetamol"], True, "one letter and a number is not enough for a brand")
check("Cutomer Care: 1800 111 222", "", [], False, "a lone brand must have its own line")
check("Colour: Iron Oxidee Red, Black ox1de of Iron", "", [], False, "misread iron oxide is still a colour")
check("Lactcse, Calcium Stearate, Zinc Stearate, Quinline Yellow", "", [], False, "fillers and a colour, also misread")
check("Acetyl salicylic acid\n60 Tablets", "", ["Aspirin"], True, "a number after the name does not disturb")
check("Lev cetirizine", "", [], False, "Levocetirizine or Cetirizine? say nothing")
check("Telmis\nTelmisartan Tablets IP", "", ["Telmisartan"], True, "torn beginning is not the brand Telmis")
check("Pantoprazole Tablets\nPanto\nNOL", "", ["Pantoprazole"], True, "two lines are not the brand Pantonol")
check("Gli\nM.L. 25\nGlimepiride and Metformin", "", ["Glimepiride", "Metformin"], True, "two lines are not the brand Gli M")
check("Iron and Folic\nAcid Tablets IP", "", ["Iron", "Folic Acid"], True, "whole words may be on two lines")
check("Neorelax\nThiocolchicoside, Aceclofenac, Paracetamol", "", ["Thiocolchicoside", "Aceclofenac", "Paracetamol"], True,
      "Neorelax has only one ingredient, so this is another one")
check("Neorelax MR\nThiocolchicoside, Aceclofenac, Paracetamol", "Neorelax MR",
      ["Thiocolchicoside", "Aceclofenac", "Paracetamol"], True, "the list knows only two of the three ingredients")
check("Monocef-0", "Monocef O", [], False, "a zero alone is an O; there is also a Monocef O CV")
check("Grilinctus", "Grilinctus", [], False, "Grilinctus L has other ingredients: do not guess")
check("Trypsin 5 mg + Chymotrypsin 5 mg", "", ["Trypsin Chymotrypsin"], True, "always sold together")
check("Vitamin B Complex with B12", "", ["Vitamin B Complex"], True, "added by hand")
check("Vitamin\nB.No. 123", "", [], False, "B of the batch number is not vitamin B")
check("Glucosamine Sulfate Potassium Chloride", "", ["Glucosamine"], True, "long name of the same thing")
check("Marketed by Biohexol Ltd", "", [], False, "a company is not the medicine Iohexol")
check("Paracetamoi Tablets", "", ["Paracetamol"], False, "a corrected letter: only a maybe")
check("Paracetamoi Tablets\nParacetamol", "", ["Paracetamol"], True, "the same name is also there with every letter right")
check("Paracetamol and Caffeene", "", ["Paracetamol", "Caffeine"], False, "one of two names is corrected")
check("Eldoper\nLoperamlde", "Eldoper", ["Loperamide"], True, "the brand confirms the corrected name")
check("Polymyxin E", "", [], False, "another letter is another antibiotic, not a misread Polymyxin B")
check("Pantopra\nzole", "", [], False, "two pieces on two lines are not one word")
check("Phenadone Syrup", "", ["Phenazone"], False, "a brand that is not in the list, one letter from an ingredient")
check("PIOZIDE M", "Piozide M", ["Gliclazide", "Pioglitazone"], False, "a brand from the list is not a misread Pimozide")
for piece in ("telmis", "statin", "tita", "trazine", "anic", "usp650", "p650"):
    assert piece not in m.brands, f"{piece}: a piece of an ingredient, of a colour or of I.P. 650 mg is no brand"
print("ALL CHECKS PASSED")
