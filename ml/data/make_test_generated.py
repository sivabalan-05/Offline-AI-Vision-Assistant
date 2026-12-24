"""Make 20 generated TEST images: 7 bus boards, 7 signs, 6 medicine strips.

These are NOT real photos. They are kept apart from data/test_set/ and must be reported as a
separate "generated test" score. Real iPhone photos are still needed for the real-life score.

To keep the test honest, nothing important is shared with the training images:
  - places, sign phrases and medicines that are in no training list,
  - other fonts (InaiMathi, Verdana, Trebuchet, Tahoma, Georgia),
  - plain backgrounds instead of the lab frames.
Rupee notes and scenes are left out: a drawn note or room would not test anything real.

Usage: python ml/data/make_test_generated.py    ->  data/test_generated/
"""

import csv
from pathlib import Path

import make_synthetic as syn  # first: it may restart Python to find libraqm
import make_medicine as med
import cv2
import numpy as np

OUT = Path(__file__).resolve().parents[2] / "data" / "test_generated"
PLACES = [("அரியலூர்", "Ariyalur"), ("பெரம்பலூர்", "Perambalur"), ("தேனி", "Theni"), ("சிவகங்கை", "Sivaganga"),
          ("விருதுநகர்", "Virudhunagar"), ("தென்காசி", "Tenkasi"), ("அரக்கோணம்", "Arakkonam"),
          ("ஆம்பூர்", "Ambur"), ("மேட்டூர்", "Mettur"), ("பழனி", "Palani"), ("காரைக்குடி", "Karaikudi")]
SIGNS = [("நீதிமன்றம்", "COURT"), ("சந்தை", "MARKET"), ("ஆய்வகம்", "LABORATORY"), ("மின்தூக்கி", "LIFT"),
         ("வரவேற்பு", "RECEPTION"), ("படிக்கட்டு", "STAIRS"), ("திரையரங்கம்", "CINEMA")]
MEDICINES = {"Gliclazide": [40, 80], "Ramipril": [5], "Fluconazole": [150], "Rosuvastatin": [10, 20],
             "Levofloxacin": [500], "Famotidine": [20, 40]}
MEDICINE_CASES = ["full", "full", "full", "no_stamp", "smudged", "stamp_only"]
LATIN = ["Verdana Bold.ttf", "Trebuchet MS Bold.ttf", "Tahoma Bold.ttf", "Georgia Bold.ttf"]


def main():
    known = {r["english"] for r in csv.DictReader(open(syn.PLACES_CSV, encoding="utf-8"))}
    assert not known & {e for _, e in PLACES}, "a test place is in the training list"
    assert not {e for _, e in syn.SIGN_PHRASES} & {e for _, e in SIGNS}, "a test sign is in the training list"
    assert not set(med.MEDICINES) & set(MEDICINES), "a test medicine is in the training list"
    syn.TAMIL_FONTS = [("InaiMathi-MN.ttc", 0), ("InaiMathi-MN.ttc", 1)] * 2
    syn.LATIN_FONTS = [(name, 0) for name in LATIN]

    rng = np.random.default_rng(2026)
    banned = syn.banned_keywords()
    places = [{"tamil": t, "english": e, "alt_english": ""} for t, e in PLACES]
    rows = []

    def save(mode, i, board, answer, keywords, note):
        scene, size = syn.paste_tilted(rng, syn.background(rng, []), board, 0.5)
        img, used = syn.camera_problems(rng, scene, size)
        while "style=led" in note and "dark" in used:  # a person must be able to read every test image
            img, used = syn.camera_problems(rng, scene, size)
        add(mode, i, answer, keywords, f"generated; {note}; size={size:.2f}; aug={'+'.join(used) or 'none'}")
        cv2.imwrite(str(OUT / rows[-1]["image_path"]), cv2.cvtColor(img, cv2.COLOR_RGB2BGR))

    def add(mode, i, answer, keywords, note):
        path = OUT / "images" / mode / f"gen_{mode}_{i:02d}.jpg"
        path.parent.mkdir(parents=True, exist_ok=True)
        rows.append(dict(zip(syn.FIELDS, [path.relative_to(OUT).as_posix(), mode, "", answer, keywords, note])))

    for i in range(7):
        route, lines, answer, keywords, note = syn.pick_bus_text(rng, places, banned)
        board, style = syn.draw_bus_board(rng, route, lines)
        save("bus", i, board, answer, keywords, f"style={style}; {note}")
    for i, (tamil, english) in enumerate(SIGNS):
        board = syn.draw_sign(rng, [(tamil, 1.0), (english, 0.7)], "notice")
        save("text", i, board, f"{tamil} / {english}", f"{tamil}|{english.lower()}", "style=sign")
    for i, (generic, case) in enumerate(zip(MEDICINES, MEDICINE_CASES)):
        m = med.pick_medicine(rng, {generic: MEDICINES[generic]})
        m["case"] = case
        answer, keywords = med.make_label(m)
        add("medicine", i, answer, keywords, "")
        note = med.make_image(rng, m, [], OUT / rows[-1]["image_path"], LATIN)
        rows[-1]["notes"] = note.replace("synthetic", "generated")

    with open(OUT / "labels.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=syn.FIELDS)
        w.writeheader()
        w.writerows(rows)
    print(f"{len(rows)} generated test images -> {OUT}")


if __name__ == "__main__":
    main()
