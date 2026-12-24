"""Make synthetic training photos of Tamil/English bus boards and signboards.

Why: we have few real photos. Rendering boards ourselves gives unlimited images whose
labels are known exactly (we wrote the text), in the styles seen in Tamil Nadu / Puducherry.

Run:
    python ml/data/make_synthetic.py                    # 300 bus + 300 text images
    python ml/data/make_synthetic.py --count 50 --modes bus

Each image is made in 4 steps:
  1. pick the text: a route number + destination from data/place_names.csv, or a sign phrase,
  2. draw the board: LED dot-matrix, painted board, or printed sign (Tamil + English),
  3. paste it on a background (frames from data/train_pool/images/scene, or plain colours),
     tilted in 3D and at a random size (= distance from the camera),
  4. add phone-camera problems: blur, motion blur, low light, noise, glare, finger, JPEG.

Output: data/synthetic/images/<mode>/*.jpg and data/synthetic/labels.csv
(same columns as data/test_set/labels.csv, so score.py and the training code read both).

Test-set safety: every route number and place name that appears in the test-set keywords
is never used here, so the test score stays honest. Same --seed = same images.

Tamil needs a text-shaping library (libraqm) so vowel signs like கொ / கை are drawn in the
right order. Install once:  conda install -n vision-assist -c conda-forge libraqm
"""

import argparse
import csv
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "data" / "synthetic"
PLACES_CSV = ROOT / "data" / "place_names.csv"
TEST_LABELS = ROOT / "data" / "test_set" / "labels.csv"
BACKGROUND_DIR = ROOT / "data" / "train_pool" / "images" / "scene"
FONT_DIR = Path("/System/Library/Fonts/Supplemental")
TAMIL_FONTS = [("Tamil Sangam MN.ttc", 0), ("Tamil Sangam MN.ttc", 1), ("Tamil MN.ttc", 0), ("Tamil MN.ttc", 1)]
LATIN_FONTS = [("Arial Bold.ttf", 0), ("Arial Black.ttf", 0), ("Arial Narrow Bold.ttf", 0), ("Arial.ttf", 0)]
# Generic words that are allowed even though a test photo contains them.
GENERIC_OK = {"பேருந்து நிலையம்", "bus stand", "bus station"}
FIELDS = ["image_path", "mode", "question", "expected_answer", "keywords", "notes"]


def ensure_tamil_shaping():
    """Restart Python with the conda lib folder on the macOS library path if libraqm isn't found."""
    from PIL import features
    if features.check("raqm"):
        return
    lib = str(Path(sys.prefix) / "lib")
    if os.environ.get("DYLD_FALLBACK_LIBRARY_PATH", "").startswith(lib):
        sys.exit("Tamil text shaping (libraqm) not available.\n"
                 "Install it:  conda install -n vision-assist -c conda-forge libraqm")
    os.environ["DYLD_FALLBACK_LIBRARY_PATH"] = lib + ":" + os.environ.get("DYLD_FALLBACK_LIBRARY_PATH", "")
    os.execv(sys.executable, [sys.executable] + sys.argv)


ensure_tamil_shaping()

import cv2  # noqa: E402  (imported after the restart above)
import numpy as np  # noqa: E402
from PIL import Image, ImageDraw, ImageFont  # noqa: E402

TAMIL_RE = re.compile(r"[\u0B80-\u0BFF]")

# Sign phrases: (Tamil, English). Kept generic; none are from the test set.
SIGN_PHRASES = [
    ("மருந்தகம்", "PHARMACY"), ("மருத்துவமனை", "HOSPITAL"), ("காவல் நிலையம்", "POLICE STATION"),
    ("தபால் நிலையம்", "POST OFFICE"), ("வங்கி", "BANK"), ("பள்ளி", "SCHOOL"), ("நூலகம்", "LIBRARY"),
    ("உணவகம்", "RESTAURANT"), ("தேநீர் கடை", "TEA SHOP"), ("கழிப்பறை", "TOILET"),
    ("குடிநீர்", "DRINKING WATER"), ("நுழைவாயில்", "ENTRANCE"), ("வெளியேறும் வழி", "EXIT"),
    ("அவசர வழி", "EMERGENCY EXIT"), ("அபாயம்", "DANGER"), ("எச்சரிக்கை", "CAUTION"),
    ("புகை பிடிக்கக் கூடாது", "NO SMOKING"), ("வேகத்தடை", "SPEED BREAKER"), ("பள்ளி மண்டலம்", "SCHOOL ZONE"),
    ("பேருந்து நிறுத்தம்", "BUS STOP"), ("ரயில் நிலையம்", "RAILWAY STATION"), ("திறந்துள்ளது", "OPEN"),
    ("மூடப்பட்டுள்ளது", "CLOSED"), ("மின்சார அபாயம்", "DANGER HIGH VOLTAGE"), ("வாகன நிறுத்தம்", "PARKING"),
]
STREET_NAMES = [("காந்தி", "Gandhi"), ("நேரு", "Nehru"), ("காமராஜர்", "Kamarajar"), ("அண்ணா", "Anna"),
                ("பாரதி", "Bharathi"), ("வள்ளுவர்", "Valluvar"), ("அம்பேத்கர்", "Ambedkar"),
                ("பெரியார்", "Periyar"), ("மிஷன்", "Mission"), ("கடற்கரை", "Beach"), ("கோவில்", "Kovil"),
                ("பஜார்", "Bazaar"), ("பள்ளி", "School"), ("ஏரிக்கரை", "Lake")]
STREET_TYPES = [("தெரு", "Street"), ("சாலை", "Road"), ("நகர்", "Nagar"), ("வீதி", "Veedhi")]


# ---------------------------------------------------------------- test-set safety

def banned_keywords():
    """All route numbers / names used as keywords in the bus and text test photos."""
    banned = set()
    with open(TEST_LABELS, newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            if row["mode"] in ("bus", "text"):
                for k in re.split(r"[;|]", row["keywords"]):
                    k = k.strip().lower()
                    if k and k not in GENERIC_OK:
                        banned.add(k)
                        banned.add(k.replace("-", "").replace(" ", ""))  # 34-a -> 34a
    return banned


def uses_banned(text, banned):
    low = text.lower()
    for k in banned:
        if TAMIL_RE.search(k):
            if k in low:
                return True
        elif re.search(rf"(?<![a-z0-9]){re.escape(k)}(?![a-z0-9])", low):
            return True
    return False


# ---------------------------------------------------------------- step 1: pick text

def load_places(banned):
    with open(PLACES_CSV, newline="", encoding="utf-8") as f:
        rows = [r for r in csv.DictReader(f) if r["kind"] != "stop_word"]
    return [r for r in rows if not uses_banned(r["tamil"] + " " + r["english"], banned)]


def place_keywords(p):
    alts = [p["english"].lower(), p["tamil"]] + [a.lower() for a in p["alt_english"].split("|") if a]
    return "|".join(alts)


def random_route(rng):
    """Like real TN routes: 21G, 102, M70, D47 (a letter in front OR behind, not both)."""
    number = str(rng.integers(1, 600))
    if rng.random() < 0.2:
        return f"{rng.choice(['M', 'D', 'S'])}{number}"
    return number + str(rng.choice(["", "", "", "A", "B", "C", "D", "E", "G", "K", "M", "N", "S", "X"]))


def pick_bus_text(rng, places, banned):
    """Return (route, board lines, expected answer, keywords, notes)."""
    while True:
        route = random_route(rng)
        dest, origin, via = (places[i] for i in rng.choice(len(places), 3, replace=False))
        layout = rng.choice(["dest", "from_to", "via"])
        if layout == "dest":
            lines = [(dest["tamil"], 1.0), (dest["english"].upper(), 0.6)]
        elif layout == "from_to":
            lines = [(f"{origin['tamil']} - {dest['tamil']}", 0.85),
                     (f"{origin['english']} - {dest['english']}".upper(), 0.55)]
        else:
            lines = [(dest["tamil"], 1.0), (f"வழி: {via['tamil']}", 0.55), (dest["english"].upper(), 0.55)]
        if rng.random() < 0.15:  # some boards are Tamil only
            lines = [ln for ln in lines if TAMIL_RE.search(ln[0])]
        all_text = route + " " + " ".join(t for t, _ in lines)
        if not uses_banned(all_text, banned):
            break
    answer = f"Route: {route}; Destination: {dest['english']} ({dest['tamil']})"
    keywords = f"{route.lower()}; {place_keywords(dest)}"
    return route, lines, answer, keywords, f"layout={layout}"


def pick_sign_text(rng, places, banned):
    """Return (lines, expected answer, keywords, kind). Re-picks if a test keyword slipped in (e.g. '56 km')."""
    while True:
        lines, answer, keywords, kind = _one_sign(rng, places)
        if not uses_banned(answer, banned):
            return lines, answer, keywords, kind


def _one_sign(rng, places):
    kind = rng.choice(["road", "street", "notice"], p=[0.35, 0.3, 0.35])
    if kind == "road":
        p = places[rng.integers(len(places))]
        km = int(rng.integers(1, 180))
        lines = [(p["tamil"], 1.0), (p["english"], 0.7)]
        if rng.random() < 0.6:
            lines.append((f"{km} கி.மீ / {km} km", 0.5))
        keywords = place_keywords(p)
    elif kind == "street":
        nt, ne = STREET_NAMES[rng.integers(len(STREET_NAMES))]
        tt, te = STREET_TYPES[rng.integers(len(STREET_TYPES))]
        lines = [(f"{nt} {tt}", 1.0), (f"{ne} {te}", 0.7)]
        keywords = f"{nt}|{ne.lower()}"
    else:
        ta, en = SIGN_PHRASES[rng.integers(len(SIGN_PHRASES))]
        r = rng.random()
        lines = [(ta, 1.0)] if r < 0.2 else [(en, 1.0)] if r < 0.3 else [(ta, 1.0), (en, 0.7)]
        keywords = f"{ta}|{en.lower()}"
    return lines, " / ".join(t for t, _ in lines), keywords, str(kind)


# ---------------------------------------------------------------- step 2: draw the board

def get_font(rng, text, px):
    name, idx = (TAMIL_FONTS if TAMIL_RE.search(text) else LATIN_FONTS)[rng.integers(4)]
    return ImageFont.truetype(str(FONT_DIR / name), px, index=idx, layout_engine=ImageFont.Layout.RAQM)


def draw_lines(rng, lines, fg, bg, base_px=90, route=None, route_colors=None):
    """Draw text lines centred on a plain board, with an optional route-number box on the left."""
    fonts = [get_font(rng, t, int(base_px * s)) for t, s in lines]
    tmp = ImageDraw.Draw(Image.new("RGB", (1, 1)))
    boxes = [tmp.textbbox((0, 0), t, font=f) for (t, _), f in zip(lines, fonts)]
    widths = [b[2] - b[0] for b in boxes]
    heights = [b[3] - b[1] for b in boxes]
    gap, pad = int(base_px * 0.25), int(base_px * 0.4)
    lines_h = sum(heights) + gap * (len(lines) - 1)
    text_w, text_h = max(widths), lines_h

    route_w = 0
    if route:
        rfont = get_font(rng, route, int(base_px * 1.3))
        rb = tmp.textbbox((0, 0), route, font=rfont)
        route_w = rb[2] - rb[0] + 2 * pad
        text_h = max(text_h, rb[3] - rb[1])
    W, H = route_w + text_w + 2 * pad, text_h + 2 * pad
    img = Image.new("RGB", (W, H), bg)
    d = ImageDraw.Draw(img)
    if route:
        rbg, rfg = route_colors
        box_w = route_w - pad // 3
        d.rectangle([0, 0, box_w, H], fill=rbg)
        d.text(((box_w - (rb[2] - rb[0])) // 2 - rb[0], (H - (rb[3] - rb[1])) // 2 - rb[1]),
               route, font=rfont, fill=rfg)
    y = (H - lines_h) // 2
    for (t, _), f, b, w, h in zip(lines, fonts, boxes, widths, heights):
        d.text((route_w + pad + (text_w - w) // 2 - b[0], y - b[1]), t, font=f, fill=fg)
        y += h + gap
    return np.array(img)


def led_effect(board, color, rng):
    """Turn a white-on-black board into an LED dot-matrix look."""
    gray = cv2.cvtColor(board, cv2.COLOR_RGB2GRAY)
    cell = int(rng.integers(5, 8))
    gh, gw = gray.shape[0] // cell, gray.shape[1] // cell
    lit = cv2.resize(gray, (gw, gh), interpolation=cv2.INTER_AREA) > 90
    out = np.zeros((gh * cell, gw * cell, 3), np.uint8)
    dim = tuple(int(c * 0.12) for c in color)
    r = max(1, int(cell * 0.4))
    for y in range(gh):
        for x in range(gw):
            cv2.circle(out, (x * cell + cell // 2, y * cell + cell // 2), r, color if lit[y, x] else dim, -1)
    return cv2.GaussianBlur(out, (0, 0), cell * 0.25)  # LED glow


def draw_bus_board(rng, route, lines):
    style = str(rng.choice(["led", "painted", "printed"], p=[0.4, 0.4, 0.2]))
    if style == "led":
        board = draw_lines(rng, lines, (255, 255, 255), (0, 0, 0), route=route,
                           route_colors=((0, 0, 0), (255, 255, 255)))
        color = [(255, 150, 0), (255, 190, 40), (60, 255, 60), (255, 60, 40)][rng.integers(4)]
        board = led_effect(board, color, rng)
    elif style == "painted":
        bg, fg = [((20, 60, 160), (255, 255, 255)), ((20, 110, 50), (255, 255, 255)),
                  ((250, 210, 0), (0, 0, 0)), ((180, 20, 20), (255, 255, 255))][rng.integers(4)]
        board = draw_lines(rng, lines, fg, bg, route=route, route_colors=(fg, bg))
    else:
        board = draw_lines(rng, lines, (10, 10, 10), (245, 245, 235), route=route,
                           route_colors=((200, 0, 0), (255, 255, 255)))
    if rng.random() < 0.6:  # bus body around the board
        body = [(200, 30, 30), (30, 80, 170), (230, 230, 230), (40, 130, 60), (240, 190, 20)][rng.integers(5)]
        m = int(board.shape[0] * rng.uniform(0.15, 0.5))
        board = cv2.copyMakeBorder(board, m, m * 2, m, m, cv2.BORDER_CONSTANT, value=body)
    return board, style


def draw_sign(rng, lines, kind):
    if kind == "road":
        bg, fg = (20, 110, 50), (255, 255, 255)
    elif kind == "street":
        bg, fg = [((20, 60, 160), (255, 255, 255)), ((240, 240, 240), (0, 0, 0))][rng.integers(2)]
    else:
        bg, fg = [((245, 245, 235), (180, 0, 0)), ((250, 210, 0), (0, 0, 0)),
                  ((180, 20, 20), (255, 255, 255)), ((245, 245, 235), (10, 10, 10))][rng.integers(4)]
    board = draw_lines(rng, lines, fg, bg)
    edge = max(3, board.shape[0] // 30)  # thin border, as on real signs
    return cv2.copyMakeBorder(board, edge, edge, edge, edge, cv2.BORDER_CONSTANT, value=fg)


# ---------------------------------------------------------------- step 3 + 4: scene and camera

def background(rng, backgrounds, w=1024, h=768):
    if backgrounds and rng.random() < 0.7:
        img = cv2.cvtColor(cv2.imread(str(backgrounds[rng.integers(len(backgrounds))])), cv2.COLOR_BGR2RGB)
        if rng.random() < 0.5:
            img = img[:, ::-1]
        return cv2.resize(img, (w, h))
    c1, c2 = rng.integers(30, 230, 3), rng.integers(30, 230, 3)
    t = np.linspace(0, 1, h)[:, None, None]
    img = (c1 * (1 - t) + c2 * t).repeat(w, axis=1)
    return np.clip(img + rng.normal(0, 8, img.shape), 0, 255).astype(np.uint8)


def paste_tilted(rng, scene, board, min_share=0.3, angle=0.0):
    """Paste the board at a random size and 3D tilt (perspective warp). Returns scene, board width share.

    min_share: smallest board width (0.3 = 30 % of the photo). angle: extra turn in degrees (hand-held items).
    """
    H, W = scene.shape[:2]
    bw = W * rng.uniform(min_share, 0.9)  # small = far away
    bh = bw * board.shape[0] / board.shape[1]
    if bh > H * 0.9:
        bw, bh = bw * H * 0.9 / bh, H * 0.9
    x0, y0 = rng.uniform(0, W - bw), rng.uniform(0, H - bh)
    j = 0.12 * min(bw, bh)
    dst = np.float32([[x0, y0], [x0 + bw, y0], [x0 + bw, y0 + bh], [x0, y0 + bh]]) + rng.uniform(-j, j, (4, 2))
    if angle:
        turn = cv2.getRotationMatrix2D((x0 + bw / 2, y0 + bh / 2), angle, 1)
        dst = dst @ turn[:, :2].T + turn[:, 2]
    src = np.float32([[0, 0], [board.shape[1], 0], [board.shape[1], board.shape[0]], [0, board.shape[0]]])
    M = cv2.getPerspectiveTransform(src, dst.astype(np.float32))
    warped = cv2.warpPerspective(board, M, (W, H))
    mask = cv2.warpPerspective(np.full(board.shape[:2], 255, np.uint8), M, (W, H))
    scene = scene.copy()
    scene[mask > 0] = warped[mask > 0]
    return scene, bw / W


def camera_problems(rng, img, size):
    """Phone-camera faults, each with some probability. Returns image and the list of faults used.

    Small boards (far away) get faults less often, so most images stay readable by a person:
    a label must never ask the model to read text that nobody could read.
    """
    used = []
    f = 1.0 if size >= 0.45 else 0.4
    if rng.random() < 0.3 * f:
        k = int(rng.choice([3, 5, 7]))
        img = cv2.GaussianBlur(img, (k, k), 0)
        used.append(f"blur{k}")
    if rng.random() < 0.2 * f:
        k = int(rng.integers(5, 13))
        kernel = np.zeros((k, k), np.float32)
        kernel[k // 2, :] = 1.0
        rot = cv2.getRotationMatrix2D((k / 2, k / 2), float(rng.uniform(0, 180)), 1)
        kernel = cv2.warpAffine(kernel, rot, (k, k))
        img = cv2.filter2D(img, -1, kernel / max(kernel.sum(), 1e-6))
        used.append("motion")
    if rng.random() < 0.3 * f:  # low light: darker + more sensor noise
        img = (255 * (img / 255.0) ** rng.uniform(1.6, 2.6)).astype(np.uint8)
        img = np.clip(img + rng.normal(0, 6, img.shape), 0, 255).astype(np.uint8)
        used.append("dark")
    else:
        img = np.clip(img * rng.uniform(0.8, 1.2) + rng.uniform(-25, 25), 0, 255).astype(np.uint8)
    if rng.random() < 0.15:  # glare spot
        h, w = img.shape[:2]
        yy, xx = np.mgrid[0:h, 0:w]
        cx, cy, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(60, 200)
        glare = np.exp(-((xx - cx) ** 2 + (yy - cy) ** 2) / (2 * r * r))[..., None] * 200
        img = np.clip(img + glare, 0, 255).astype(np.uint8)
        used.append("glare")
    if rng.random() < 0.08:  # finger at the edge of the lens
        h, w = img.shape[:2]
        img = np.ascontiguousarray(img)
        skin = (int(rng.integers(150, 200)), int(rng.integers(100, 140)), int(rng.integers(80, 120)))
        cv2.ellipse(img, (int(rng.choice([0, w])), int(rng.uniform(h * 0.5, h))),
                    (int(w * 0.12), int(h * 0.35)), 0, 0, 360, skin, -1)
        used.append("finger")
    _, enc = cv2.imencode(".jpg", np.ascontiguousarray(img), [cv2.IMWRITE_JPEG_QUALITY, int(rng.integers(40, 92))])
    return cv2.imdecode(enc, cv2.IMREAD_UNCHANGED), used


# ---------------------------------------------------------------- main

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--count", type=int, default=300, help="images per mode")
    ap.add_argument("--modes", default="bus,text", help="comma list: bus,text")
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--out", type=Path, default=OUT_DIR)
    args = ap.parse_args()

    rng = np.random.default_rng(args.seed)
    banned = banned_keywords()
    places = load_places(banned)
    backgrounds = sorted(BACKGROUND_DIR.glob("*.jpg")) if BACKGROUND_DIR.is_dir() else []
    print(f"{len(places)} places usable, {len(banned)} test keywords held out, "
          f"{len(backgrounds)} background photos")

    rows = []
    for mode in args.modes.split(","):
        if mode not in ("bus", "text"):
            sys.exit(f"unknown mode {mode}: synthetic images are made only for bus and text")
        img_dir = args.out / "images" / mode
        img_dir.mkdir(parents=True, exist_ok=True)
        for old in img_dir.glob("syn_*.jpg"):  # same seed must give the same set
            old.unlink()
        for i in range(args.count):
            if mode == "bus":
                route, lines, answer, keywords, note = pick_bus_text(rng, places, banned)
                board, style = draw_bus_board(rng, route, lines)
            else:
                lines, answer, keywords, kind = pick_sign_text(rng, places, banned)
                board, style, note = draw_sign(rng, lines, kind), "sign", f"kind={kind}"
            if not any(re.search("[A-Za-z]{3}", text) for text, _ in lines):
                note += "; tamil_only"  # the VLM must not be asked for the English name
            scene, size = paste_tilted(rng, background(rng, backgrounds), board)
            img, used = camera_problems(rng, scene, size)
            path = img_dir / f"syn_{mode}_{i:05d}.jpg"
            cv2.imwrite(str(path), cv2.cvtColor(img, cv2.COLOR_RGB2BGR), [cv2.IMWRITE_JPEG_QUALITY, 92])
            rows.append({"image_path": path.relative_to(args.out).as_posix(), "mode": mode,
                         "question": "",  # empty = default mode prompt, same as the test set
                         "expected_answer": answer, "keywords": keywords,
                         "notes": f"synthetic; style={style}; {note}; size={size:.2f}; "
                                  f"aug={'+'.join(used) or 'none'}"})
        print(f"[{mode}] {args.count} images -> {img_dir}")

    with open(args.out / "labels.csv", "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=FIELDS)
        writer.writeheader()
        writer.writerows(rows)
    print(f"Labels: {args.out / 'labels.csv'} ({len(rows)} rows)")


if __name__ == "__main__":
    main()
