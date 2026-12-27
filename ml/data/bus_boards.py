"""The photos for the bus board detector: check the list, download the photos, pack them for Kaggle.

data/bus_boards.csv has one row per photo: file, part (train, val or test), boards, where it comes from, photographer, licence.
'boards' holds left, top, right, bottom in percent of the photo, several boards separated by ;. Empty = no board in the photo.
What counts as a board: every place on a bus that says where it goes (route number, destination, list of stops). Not a board:
number plate, company name, advert, empty display.

All photos of one photographer are in the same part. So the test shows how the model does on buses it has never seen.

Usage: python ml/data/bus_boards.py get     ->  missing photos to data/public/images/ (Wikimedia allows only a few a minute)
       python ml/data/bus_boards.py pack    ->  data/kaggle/boards/vision-assist-boards.zip, never with test photos
"""

import csv
import hashlib
import io
import shutil
import sys
import time
import urllib.error
import urllib.request
from collections import Counter
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]
LIST = ROOT / "data" / "bus_boards.csv"
PHOTOS = ROOT / "data" / "public" / "images"
PACK = ROOT / "data" / "kaggle" / "boards"
LONG_SIDE = 1280
# They took the 7 bus photos of our first test set (data/test_set), so their photos are never used for training.
TEST_PHOTOGRAPHERS = {"VtTN", "Rsrikanth05", "BESTpedia", "Raybellrich"}


def read_list():
    with open(LIST, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def part_of(photographer, india=True):
    """Same name, same part. Photos from India: about 60 % train, 10 % val, 30 % test. Other countries: never in the test."""
    if photographer in TEST_PHOTOGRAPHERS:
        return "test"
    number = int(hashlib.sha1(photographer.encode()).hexdigest(), 16) % 100
    if not india:
        return "train" if number < 90 else "val"
    return "train" if number < 60 else "val" if number < 70 else "test"


def boxes(boards):
    return [[float(v) for v in box.split()] for box in boards.split(";") if box.strip()]


def yolo_lines(boards):
    """One line per board, as YOLO wants it: class 0, centre, width and height, from 0 to 1."""
    return [f"0 {(l + r) / 200:.6f} {(t + b) / 200:.6f} {(r - l) / 100:.6f} {(b - t) / 100:.6f}" for l, t, r, b in boxes(boards)]


def problems(rows):
    found, part, seen = [], {}, set()
    for row in rows:
        name, author = row["photo"], row["author"]
        if name in seen:
            found.append(f"{name} is in the list twice")
        seen.add(name)
        if not author or not row["licence"]:
            found.append(f"{name}: no author or licence")
        elif part.setdefault(author, row["part"]) != row["part"]:
            found.append(f"{author} is in {part[author]} and {row['part']}")
        for l, t, r, b in boxes(row["boards"]):
            if not (0 <= l < r <= 100 and 0 <= t < b <= 100):
                found.append(f"{name}: wrong box {l:g} {t:g} {r:g} {b:g}")
    return found


def get(rows):
    for row in rows:
        path = PHOTOS / row["photo"]
        if path.exists():
            continue
        request = urllib.request.Request(row["image_url"], headers={"User-Agent": "bus-board-study/0.1 (student project)"})
        while True:
            try:
                data = urllib.request.urlopen(request, timeout=60).read()
                break
            except urllib.error.HTTPError as error:
                if error.code != 429:  # 429 = too many requests, wait as long as the server asks
                    raise
                time.sleep(int(error.headers.get("Retry-After") or 60) + 5)
        photo = ImageOps.exif_transpose(Image.open(io.BytesIO(data))).convert("RGB")
        photo.thumbnail((LONG_SIDE, LONG_SIDE))
        path.parent.mkdir(parents=True, exist_ok=True)
        photo.save(path, quality=90)
        print(row["photo"], flush=True)
        time.sleep(9 if "wikimedia" in row["image_url"] else 0)


def pack(rows):
    folder = PACK / "pack"
    if folder.exists():
        shutil.rmtree(folder)  # only copies made by this script
    for row in rows:
        if row["part"] not in ("train", "val"):
            continue
        for kind in ("images", "labels"):
            (folder / kind / row["part"]).mkdir(parents=True, exist_ok=True)
        name = Path(row["photo"])
        shutil.copy(PHOTOS / name, folder / "images" / row["part"])
        (folder / "labels" / row["part"] / f"{name.stem}.txt").write_text("\n".join(yolo_lines(row["boards"])))
    zip_path = Path(shutil.make_archive(str(PACK / "vision-assist-boards"), "zip", folder))
    print(f"{zip_path}  ({zip_path.stat().st_size / 1e6:.0f} MB)")


def main():
    rows = read_list()
    if problems(rows):
        raise SystemExit("\n".join(problems(rows)))
    for part in ("train", "val", "test"):
        counts = Counter(bool(row["boards"]) for row in rows if row["part"] == part)
        print(f"{part}: {counts[True]} photos with a board, {counts[False]} without")
    {"get": get, "pack": pack}[sys.argv[1]](rows)


if __name__ == "__main__":
    main()
