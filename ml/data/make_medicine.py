"""Make synthetic training photos of medicine strips and boxes.

Why: we have no real strip photos to train on, and every base model invented expiry dates.
So many images here have no readable expiry, and the right answer is then "not visible".

Run:  python ml/data/make_medicine.py            # 300 images, about 2 minutes

Steps:
  1. pick a medicine: a real generic name with a real strength, often with an INVENTED brand name
     (the model must read the strip, not remember famous brands),
  2. draw a foil strip or a box with a stamp: batch, MFG date, EXP date, price,
  3. paste it on a background and add camera faults (same code as make_synthetic.py),
  4. read the photo with PaddleOCR. A field that OCR cannot read gets the answer "not visible".
     This is the app's safety rule: speak the strength and expiry only if OCR confirms them.

Four cases:  full        everything is printed
             no_stamp    the end with the stamp is cut off
             smudged     EXP value rubbed off, MFG date still there (MFG must not be read as EXP)
             stamp_only  only the stamp is visible, no name

Output: data/synthetic/images/medicine/*.jpg and data/synthetic/labels_medicine.csv
Medicines in the test photos (and in the generated test set) are never used here.
"""

import argparse
import csv
import re
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "data"))
sys.path.insert(0, str(ROOT / "ml" / "ocr"))
import make_synthetic as syn  # noqa: E402  (first: it may restart Python to find libraqm)

import cv2  # noqa: E402
import numpy as np  # noqa: E402
from PIL import Image, ImageDraw, ImageFont  # noqa: E402

MEDICINES = {  # generic name: strengths in mg
    "Azathioprine": [25, 50], "Amlodipine": [2.5, 5, 10], "Atorvastatin": [10, 20, 40],
    "Cetirizine": [5, 10], "Rabeprazole": [10, 20], "Omeprazole": [20], "Losartan": [25, 50],
    "Telmisartan": [20, 40, 80], "Ibuprofen": [200, 400], "Diclofenac": [50], "Amoxicillin": [250, 500],
    "Cefixime": [100, 200], "Ciprofloxacin": [250, 500], "Domperidone": [10], "Ondansetron": [4, 8],
    "Montelukast": [10], "Glimepiride": [1, 2], "Levocetirizine": [5], "Metoprolol": [25, 50],
    "Clopidogrel": [75], "Aspirin": [75, 150], "Doxycycline": [100], "Albendazole": [400],
}
BRAND_PARTS = (["Zor", "Vel", "Kad", "Nim", "Tru", "Bex", "Lum", "Rav", "Sof", "Pel", "Dax", "Mir"],
               ["va", "to", "ri", "ne", "lo", "ma", "cu", "di"],
               ["met", "zin", "cap", "dol", "fen", "lix", "tab", "ron", "pex", "sid"])
CASES, CASE_SHARE = ["full", "no_stamp", "smudged", "stamp_only"], [0.55, 0.15, 0.15, 0.15]
STAMP_FONTS = ["Courier New Bold.ttf", "Arial Narrow Bold.ttf", "Arial Bold.ttf"]
MONTHS = "JAN FEB MAR APR MAY JUN JUL AUG SEP OCT NOV DEC".split()
NEAR_OK = 0.8


# ---------------------------------------------------------------- step 1: pick the text

def pick_medicine(rng, medicines=MEDICINES):
    generic = str(rng.choice(sorted(medicines)))
    brand = "".join(str(rng.choice(p)) for p in BRAND_PARTS) if rng.random() < 0.65 else ""
    mfg = int(rng.integers(2024 * 12, 2026 * 12 + 11))  # months since year 0
    exp = mfg + int(rng.choice([18, 24, 36]))
    style = rng.integers(3)

    def date(m):
        year, month = m // 12, m % 12
        return [f"{month + 1:02d}/{year}", f"{MONTHS[month]} {year}", f"{MONTHS[month]}.{year % 100}"][style]

    return {"generic": generic, "brand": brand, "strength": f"{rng.choice(medicines[generic]):g}",
            "mfg": date(mfg), "exp": date(exp), "case": str(rng.choice(CASES, p=CASE_SHARE)),
            "batch": "".join(rng.choice(list("ABDGKLMTX"), 2)) + str(rng.integers(1000, 9999))}


# ---------------------------------------------------------------- step 2: draw the strip or box

def font(name, px):
    return ImageFont.truetype(str(syn.FONT_DIR / name), px)


def foil(rng, w, h):
    """Silver or tinted foil: diagonal shine, small noise and two rows of tablet bumps."""
    tint = np.array([(205, 207, 212), (205, 207, 212), (222, 200, 150), (165, 195, 220)][rng.integers(4)], float)
    yy, xx = np.mgrid[0:h, 0:w]
    img = tint + 16 * np.sin((xx + yy * rng.uniform(0.3, 1.5)) / rng.uniform(50, 120))[..., None]
    for cy in (h * 0.27, h * 0.73):
        for cx in np.arange(0.1, 1, 0.2) * w:
            ring = np.abs(np.hypot(xx - cx, yy - cy) - h * 0.17)
            img -= 18 * np.exp(-(ring / 5) ** 2)[..., None]
    return np.clip(img + rng.normal(0, 4, img.shape), 0, 255).astype(np.uint8)


def draw_stamp(rng, med, h, ink):
    """Stamp panel: a white image with ink text; it is multiplied onto the pack later."""
    f = font(str(rng.choice(STAMP_FONTS)), 34)
    lines = [f"B.No. {med['batch']}", f"MFG. {med['mfg']}", f"EXP. {med['exp']}", f"MRP Rs.{rng.integers(12, 300)}.00"]
    if rng.random() < 0.3:
        lines[0], lines[1] = lines[1], lines[0]
    panel = Image.new("RGB", (330, h), "white")
    d = ImageDraw.Draw(panel)
    y = (h - 4 * 52) // 2
    for line in lines:
        d.text((14, y), line, font=f, fill=ink)
        if line.startswith("EXP") and med["case"] == "smudged":
            x0 = 14 + int(d.textlength("EXP. ", font=f))
            smear = np.full((h, 330), 255, np.uint8)  # rubbed off: only soft random streaks are left
            for _ in range(int(rng.integers(2, 6))):
                a, b = (int(v) for v in rng.integers(x0, 320, 2))
                cv2.line(smear, (a, y + int(rng.integers(4, 38))), (b, y + int(rng.integers(4, 38))),
                         int(rng.integers(90, 200)), int(rng.integers(3, 14)))
            smear = cv2.GaussianBlur(smear, (0, 0), float(rng.uniform(3, 8)))
            d.rectangle((x0, y - 4, 330, y + 44), fill="white")
            panel = Image.fromarray(np.minimum(np.array(panel), smear[..., None]))
            d = ImageDraw.Draw(panel)
        y += 52
    return np.array(panel)


def draw_pack(rng, med, latin_fonts=None):
    """Draw one strip or box. Returns the image and its style."""
    fonts = latin_fonts or [name for name, _ in syn.LATIN_FONTS]
    style = "strip" if rng.random() < 0.7 else "box"
    w, h = 760, int(rng.integers(300, 400))
    ink = [(20, 40, 130), (150, 20, 30), (20, 20, 20), (10, 90, 60)][rng.integers(4)]
    if style == "strip":
        pack = foil(rng, w + 330, h)
    else:
        pack = np.full((h, w + 330, 3), 246, np.uint8)
        pack[int(h * 0.86):] = ink
    main = Image.fromarray(pack[:, :w].copy())
    d = ImageDraw.Draw(main)
    if med["case"] != "stamp_only":
        generic = f"{med['generic']} Tablets IP"
        big, small = (med["brand"], f"{generic} {med['strength']} mg") if med["brand"] else (generic, "")
        name_font = str(rng.choice(fonts))
        px = 92
        while d.textlength(f"{big} {med['strength']}", font=font(name_font, px)) > w - 60:
            px -= 4
        d.text((30, h * 0.12), f"{big} {med['strength']}" + ("" if small else " mg"),
               font=font(name_font, px if small else int(px * 0.9)), fill=ink)
        if small:
            d.text((30, h * 0.46), small, font=font("Arial Bold.ttf", 38), fill=ink)
        d.text((30, h * 0.63), "Store in a cool, dry place. Keep out of reach of children.",
               font=font("Arial.ttf", 22), fill=ink)
        d.text((30, h * 0.72), "To be sold by retail on prescription only.", font=font("Arial.ttf", 22), fill=ink)
    pack[:, :w] = np.array(main)
    if med["case"] == "no_stamp":
        return pack[:, :w].copy(), style
    stamp = draw_stamp(rng, med, h, (30, 30, 30))
    pack[:, w:] = (pack[:, w:].astype(float) * stamp / 255).astype(np.uint8)
    return (pack[:, w - 60:].copy() if med["case"] == "stamp_only" else pack), style


# ---------------------------------------------------------------- step 4: labels

def squash(text):
    return re.sub(r"[^a-z0-9]", "", text.lower())


def make_label(med, text=None):
    """Answer and keywords. text = what OCR read; a field it could not read becomes 'not visible'.

    Without text (generated test set) everything that is printed counts as visible.
    """
    from tamil_ocr_test import near_score
    low = (text or "").lower()
    printed_name = med["case"] != "stamp_only"
    names = [n for n in (med["brand"], med["generic"])
             if n and printed_name and (text is None or near_score(low, n.lower()) >= NEAR_OK)]
    strength = printed_name and (text is None or
                                 re.search(rf"(?<![\d.]){re.escape(med['strength'])}(?![\d.]*\d)", low))
    expiry = med["case"] in ("full", "stamp_only") and (text is None or squash(med["exp"]) in squash(text))
    name = names[0] + (f" ({names[1]})" if len(names) > 1 else "") if names else "not visible"
    answer = (f"Name: {name}; Strength: {med['strength'] + ' mg' if strength else 'not visible'}; "
              f"Expiry: {med['exp'] if expiry else 'not visible'}")
    keywords = "; ".join(["|".join(n.lower() for n in names) or "name: not visible",
                          med["strength"] if strength else "strength: not visible",
                          med["exp"].lower() if expiry else "expiry: not visible"])
    return answer, keywords


def make_image(rng, med, backgrounds, path, latin_fonts=None):
    pack, style = draw_pack(rng, med, latin_fonts)
    # A blind user holds the strip close (guided capture), but not straight.
    scene, size = syn.paste_tilted(rng, syn.background(rng, backgrounds), pack, 0.6, float(rng.normal(0, 8)))
    img, used = syn.camera_problems(rng, scene, size)
    cv2.imwrite(str(path), cv2.cvtColor(img, cv2.COLOR_RGB2BGR), [cv2.IMWRITE_JPEG_QUALITY, 92])
    return (f"synthetic; style={style}; case={med['case']}; medicine={med['generic']}; size={size:.2f}; "
            f"aug={'+'.join(used) or 'none'}")


def draw_and_read(numbers, seed, out):
    """One worker: draw these images and read them back with OCR. Image i always gets the same random seed."""
    from tamil_ocr_test import make_paddle
    ocr = make_paddle()
    backgrounds = sorted(syn.BACKGROUND_DIR.glob("*.jpg"))
    done = []
    for i in numbers:
        rng = np.random.default_rng([seed, i])
        med = pick_medicine(rng)
        path = out / f"syn_medicine_{i:05d}.jpg"
        note = make_image(rng, med, backgrounds, path)
        done.append((i, med, path, note, ocr(path)))
    return done


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--count", type=int, default=300)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--workers", type=int, default=3, help="OCR processes that run at the same time")
    args = ap.parse_args()

    out = syn.OUT_DIR / "images" / "medicine"
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("syn_medicine_*.jpg"):
        old.unlink()
    n = args.workers
    with ProcessPoolExecutor(n) as pool:
        jobs = [pool.submit(draw_and_read, range(k, args.count, n), args.seed, out) for k in range(n)]
        done = sorted((d for job in jobs for d in job.result()), key=lambda d: d[0])

    rows, printed, read = [], [0, 0, 0], [0, 0, 0]
    for _, med, path, note, text in done:
        answer, keywords = make_label(med, text)
        for k, (truth, seen) in enumerate(zip(make_label(med)[0].split("; "), answer.split("; "))):
            printed[k] += "not visible" not in truth
            read[k] += "not visible" not in seen
        rows.append(dict(zip(syn.FIELDS, [path.relative_to(syn.OUT_DIR).as_posix(), "medicine", "",
                                          answer, keywords, note])))
    with open(syn.OUT_DIR / "labels_medicine.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=syn.FIELDS)
        w.writeheader()
        w.writerows(rows)
    for k, field in enumerate(("name", "strength", "expiry")):
        print(f"{field:9s} printed on {printed[k]:3d}, read by OCR on {read[k]:3d}")
    print(f"{len(rows)} images -> {out}")


if __name__ == "__main__":
    main()
