"""Make data/town_names.csv: towns that a bus board can show, for ml/ocr/place_match.py.

Why: the hand-made list (data/place_names.csv) has only 91 rows. A town that was missing there was announced as its
look-alike: NELLORE as Vellore, MANGALORE as Bengaluru. With the right town in the list, that one wins.

Which towns:  Tamil Nadu and Puducherry from 5,000 people, the neighbour states from 50,000, and all capitals of states
              and districts. Source: GeoNames (geonames.org), CC BY 4.0.
Their names:  Wikidata (CC0), found by the GeoNames number. Another English spelling is kept only if it looks like the
              main name or if GeoNames knows it too ("Cochin"), because some entries are suburbs or old kingdoms.
              A town without a Tamil name in both sources gets only the English one.
By hand:      short names that are painted on buses (கோவை) and Tamil names that both sources lack (BY_HAND).
Left out:     names that data/place_names.csv has already. That file stays as it is: the synthetic pictures use it.

Run:     python ml/data/make_town_names.py      (downloads 6 MB and asks Wikidata once, then 1 second)
Output:  data/town_names.csv
"""

import csv
import difflib
import io
import json
import re
import sys
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "ocr"))
from place_match import PLACES_CSV, TOWNS_CSV, clean, is_tamil  # noqa: E402

RAW = ROOT / "data" / "raw" / "town_list"
GEONAMES = "https://download.geonames.org/export/dump/cities5000.zip"
WIKIDATA = "https://query.wikidata.org/sparql"
AGENT = {"User-Agent": "town-list/0.1 (student project; python-urllib)", "Accept": "application/sparql-results+json"}
STATES = {"25": "Tamil Nadu", "22": "Puducherry", "13": "Kerala", "19": "Karnataka", "02": "Andhra Pradesh", "40": "Telangana"}
HOME = ("Tamil Nadu", "Puducherry")
CAPITALS = ("PPLC", "PPLA", "PPLA2")  # GeoNames codes: country, state, district
BY_HAND = """கோவை=Coimbatore, நெல்லை=Tirunelveli, தஞ்சை=Thanjavur, குடந்தை=Kumbakonam, நாகை=Nagapattinam, புதுகை=Pudukkottai
பாண்டி=Puducherry, பாண்டிச்சேரி=Puducherry, புதுவை=Puducherry, காஞ்சி=Kanchipuram, செங்கை=Chengalpattu, உதகை=Ooty
உதகமண்டலம்=Ooty, கோபி=Gobichettipalayam, குமரி=Kanyakumari, தேனி=Theni, சங்கரன்கோவில்=Sankarankovil, திருமங்கலம்=Tirumangalam
ஒட்டன்சத்திரம்=Oddanchatram|Oddanchathiram, வெள்ளக்கோவில்=Vellakoil|Vellakkovil, செங்கோட்டை=Sengottai|Shenkottai
மார்த்தாண்டம்=Marthandam, குமுளி=Kumily|Kumuli, வள்ளியூர்=Valliyur|Valliyoor, குன்றத்தூர்=Kundrathur, மதுரவாயல்=Maduravoyal
மறைமலை நகர்=Maraimalai Nagar, வளசரவாக்கம்=Valasaravakkam, பள்ளிக்கரணை=Pallikaranai, மீனம்பாக்கம்=Meenambakkam
பெருங்களத்தூர்=Perungalathur|Perunkalattu, திருவெறும்பூர்=Thiruverumbur|Tiruverumbur, துவாக்குடி=Thuvakudi|Tuvagudi
மண்ணச்சநல்லூர்=Manachanallur|Mannachanallur, இளையான்குடி=Ilayangudi|Ilaiyankudi, பரமத்தி வேலூர்=Paramathi Velur
மேச்சேரி=Mecheri|Mechcheri, சரவணம்பட்டி=Saravanampatti, துடியலூர்=Thudiyalur|Tudiyalur, வடவள்ளி=Vadavalli
திருக்கழுக்குன்றம்=Thirukazhukundram|Tirukkalikkunram, ஆரல்வாய்மொழி=Aralvaimozhi|Aramboli, பணகுடி=Panagudi|Panakkudi
திட்டக்குடி=Thittakudi|Tittagudi, சின்னாளப்பட்டி=Chinnalapatti"""
QUERY = """SELECT ?gn ?item ?ta ?en (GROUP_CONCAT(DISTINCT ?other; separator='|') AS ?alts) WHERE {
  VALUES ?gn { %s } ?item wdt:P1566 ?gn .
  OPTIONAL { ?item rdfs:label ?ta FILTER(lang(?ta) = 'ta') } OPTIONAL { ?item rdfs:label ?en FILTER(lang(?en) = 'en') }
  OPTIONAL { ?item skos:altLabel ?other FILTER(lang(?other) = 'en') } } GROUP BY ?gn ?item ?ta ?en"""


def read_towns():
    """The chosen towns of GeoNames, the largest first."""
    path = RAW / "cities5000.zip"
    if not path.exists():
        RAW.mkdir(parents=True, exist_ok=True)
        urllib.request.urlretrieve(GEONAMES, path)
    towns = []
    with zipfile.ZipFile(path) as z:
        for line in io.TextIOWrapper(z.open("cities5000.txt"), encoding="utf-8"):
            c = line.rstrip("\n").split("\t")  # number, name, name in plain letters, other names, ...
            state = STATES.get(c[10]) if c[8] == "IN" else None
            if state and (c[7] in CAPITALS or (state in HOME or int(c[14]) >= 50_000)):
                towns.append({"number": c[0], "name": c[2], "others": c[3].split(","), "state": state, "people": int(c[14])})
    return sorted(towns, key=lambda t: -t["people"])


def read_wikidata(numbers):
    """{GeoNames number: entry with ta, en, alts}. If a town has two entries, the one with a Tamil name counts."""
    path = RAW / f"wikidata_{len(numbers)}.json"
    if not path.exists():
        query = QUERY % " ".join(f'"{n}"' for n in numbers)
        data = urllib.parse.urlencode({"query": query, "format": "json"}).encode()
        with urllib.request.urlopen(urllib.request.Request(WIKIDATA, data, AGENT), timeout=70) as answer:
            rows = json.load(answer)["results"]["bindings"]
        path.write_text(json.dumps([{k: v["value"] for k, v in r.items()} for r in rows], ensure_ascii=False))
    entries = {}
    for r in sorted(json.loads(path.read_text()), key=lambda r: ("ta" not in r, r["item"])):
        entries.setdefault(r["gn"], r)
    return entries


def alike(a, b):
    return difflib.SequenceMatcher(None, clean(a), clean(b), autojunk=False).ratio() >= 0.7


def bare(name):
    """'ஆத்தூர் (சேலம்)' -> 'ஆத்தூர்', 'Mangalam, Tiruppur' -> 'Mangalam', without 'taluk' and 'mandal'."""
    return re.sub(r" (வட்டம்|மண்டலம்)$", "", re.split(r"\s*[(,]| - ", name)[0].strip())


def make_rows(towns, entries, known):
    """One row per place. known: {cleaned spelling: main English name} of the places that are in the other list."""
    rows, seen = [], dict(known)
    for pair in re.split(r", |\n", BY_HAND):
        tamil, names = pair.split("=")
        english, *others = names.split("|")
        seen.update({clean(n): english for n in [tamil, english, *others]})
        rows.append({"tamil": tamil, "english": english, "kind": "town", "region": "Tamil Nadu", "alt_english": "|".join(others)})
    for t in towns:
        e = entries.get(t["number"], {})
        english = bare(e.get("en") or t["name"])
        tamil = next((bare(n) for n in [e.get("ta", ""), *t["others"]] if is_tamil(n)), "")
        in_geonames = {clean(n) for n in t["others"]}
        others = [n for n in [t["name"], *e.get("alts", "").split("|")]
                  if n.isascii() and "," not in n and (alike(n, english) or clean(n) in in_geonames)]
        main = next((seen[clean(n)] for n in [tamil, english, *others] if clean(n) in seen), english)
        new = [n for n in dict.fromkeys([tamil, english, *others]) if clean(n) and clean(n) not in seen]
        if not new:
            continue
        seen.update({clean(n): main for n in new})
        rows.append({"tamil": tamil if tamil in new else "", "english": main, "kind": "town", "region": t["state"],
                     "alt_english": "|".join(n for n in new if n not in (tamil, main))})
    return rows


def main():
    with open(PLACES_CSV, newline="", encoding="utf-8") as f:
        known = {clean(n): r["english"] for r in csv.DictReader(f)
                 for n in [r["tamil"], r["english"], *r["alt_english"].split("|")] if clean(n)}
    towns = read_towns()
    rows = make_rows(towns, read_wikidata([t["number"] for t in towns]), known)
    with open(TOWNS_CSV, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, ["tamil", "english", "alt_english", "kind", "region"], lineterminator="\n")
        w.writeheader()
        w.writerows(rows)
    print(f"{len(towns)} towns -> {len(rows)} rows, {sum(bool(r['tamil']) for r in rows)} with a Tamil name")


if __name__ == "__main__":
    main()
