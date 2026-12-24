"""Get small samples of public datasets and save them in our labels.csv format (data/public/).

  currency  Indian Currency Dataset, Mendeley Data 8ckhkssyn3, CC BY 4.0. The zip is 7.4 GB, so we read only
            its file list and the photos we need (HTTP "range" requests), not the whole file.
  currency_old_new  Indian Currency Dataset, doi 10.17632/48ympv8jjf.1, CC BY 4.0, from its Hugging Face copy. Old and new
            designs, another phone. Used only by the note classifier (ml/train/currency_classifier.py).
  text      IndicSTR12-Tamil, IIIT Hyderabad, CC BY 4.0. Real Tamil word crops with their text.
  scene     VizWiz-Captions (photos taken by blind people), from the Hugging Face copy lmms-lab/VizWiz-Caps.

Photos are saved with the long side at most 1024 px. Names used as test-set keywords are left out of 'text'.

Usage: python ml/data/fetch_public.py [--parts currency,text,scene] [--notes 45] [--scenes 300]
"""

import argparse
import csv
import io
import json
import sys
import threading
import time
import urllib.parse
import urllib.request
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "baseline"))
from score import contains, norm, parse_keywords  # noqa: E402

OUT = ROOT / "data" / "public"
NOTES_ZIP = "https://data.mendeley.com/public-api/zip/8ckhkssyn3/download/1"
MOTO_API = "https://huggingface.co/api/datasets/CaptainNemo18/IndianCurrencyDataset"
MOTO_FILES = "https://huggingface.co/datasets/CaptainNemo18/IndianCurrencyDataset/resolve/main"
TAMIL_ZIP = "https://ilocr.iiit.ac.in/public/scenetext/phase-0/v0.5/tamil/IndicSTR12/train.zip"
VIZWIZ_ROWS = "https://datasets-server.huggingface.co/rows?dataset=lmms-lab/VizWiz-Caps&config=default&split=val"
VIZWIZ_TOTAL = 7750
FIELDS = ["image_path", "mode", "question", "expected_answer", "keywords", "notes"]
NOTE_WORDS = {"10": "ten", "20": "twenty", "50": "fifty", "100": "hundred", "200": "two hundred",
              "500": "five hundred", "2000": "two thousand"}


def get(url, start=None, end=None):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    if start is not None:
        req.add_header("Range", f"bytes={start}-{end}")
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                if start is not None and r.status != 206:
                    sys.exit("Server ignored the range request; stopping so we don't download the whole file")
                return r.read(), r.headers
        except OSError:  # connection dropped: wait a little and try again
            if attempt == 3:
                raise
            time.sleep(2 * (attempt + 1))


class RemoteFile(io.RawIOBase):
    """A file on a web server that zipfile can read piece by piece."""

    def __init__(self, url):
        self.url, self.pos = url, 0
        self.size = int(get(url, 0, 0)[1]["Content-Range"].split("/")[1])

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, offset, whence=0):
        self.pos = offset + (0, self.pos, self.size)[whence]
        return self.pos

    def readinto(self, buffer):
        if self.pos >= self.size or not len(buffer):
            return 0
        data, _ = get(self.url, self.pos, min(self.pos + len(buffer), self.size) - 1)
        buffer[:len(data)] = data
        self.pos += len(data)
        return len(data)


def save_photo(data, rel_path):
    img = ImageOps.exif_transpose(Image.open(io.BytesIO(data))).convert("RGB")
    img.thumbnail((1024, 1024))
    path = OUT / rel_path
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, quality=90)


def spread(items, n):
    """n items spread evenly over the list (neighbours are often almost the same photo)."""
    return items if len(items) <= n else [items[i * len(items) // n] for i in range(n)]


def currency(n):
    names = zipfile.ZipFile(io.BufferedReader(RemoteFile(NOTES_ZIP), 1 << 20)).infolist()
    jobs = []
    for value in NOTE_WORDS:
        photos = [i for i in names if Path(i.filename).parent.name == value
                  and i.filename.lower().endswith((".jpg", ".jpeg", ".png"))]
        jobs += [(value, k, info) for k, info in enumerate(spread(photos, n))]

    local = threading.local()  # each worker opens the remote zip once and keeps it

    def one(job):
        value, k, info = job
        rel = f"images/currency/note_{value}_{k:03d}.jpg"
        if not (OUT / rel).exists():
            if not hasattr(local, "zip"):
                local.zip = zipfile.ZipFile(io.BufferedReader(RemoteFile(NOTES_ZIP), 1 << 20))
            save_photo(local.zip.read(info), rel)
        return {"image_path": rel, "mode": "currency", "question": "", "expected_answer": f"{value} rupees",
                "keywords": f"{value}|{NOTE_WORDS[value]}", "notes": f"mendeley 8ckhkssyn3; {info.filename}"}

    with ThreadPoolExecutor(6) as pool:
        return list(pool.map(one, jobs))


def currency_old_new(n):
    """n different photos per value. The dataset repeats photos as edited copies; we take the smallest file of each."""
    def listing(value):
        url, files = f"{MOTO_API}/tree/main/Rs.{value}?limit=1000", []
        while url:
            data, headers = get(url)
            files += [f for f in json.loads(data) if f["path"].lower().endswith(".jpg")]
            url = headers["Link"].split(";")[0].strip("<> ") if 'rel="next"' in (headers["Link"] or "") else None
        originals = {}
        for f in files:
            photo = f["path"].split("original_")[-1].split(".jpg")[0]
            if photo not in originals or f["size"] < originals[photo]["size"]:
                originals[photo] = f
        return [(value, k, originals[p]["path"]) for k, p in enumerate(spread(sorted(originals), n))]

    def one(job):
        value, k, path = job
        rel = f"images/currency_old_new/moto_{value}_{k:03d}.jpg"
        if not (OUT / rel).exists():
            save_photo(get(f"{MOTO_FILES}/{urllib.parse.quote(path)}")[0], rel)
        return {"image_path": rel, "mode": "currency", "question": "", "expected_answer": f"{value} rupees",
                "keywords": f"{value}|{NOTE_WORDS[value]}", "notes": f"doi 10.17632/48ympv8jjf.1; {path}"}

    with ThreadPoolExecutor(6) as pool:
        jobs = [job for found in pool.map(listing, NOTE_WORDS) for job in found]
        return list(pool.map(one, jobs))


def text():
    local = ROOT / "data" / "raw" / "public" / "indicstr_tamil" / "train.zip"
    if not local.exists():
        local.parent.mkdir(parents=True, exist_ok=True)
        local.write_bytes(get(TAMIL_ZIP)[0])
    with open(ROOT / "data" / "test_set" / "labels.csv", newline="", encoding="utf-8") as f:
        held_out = [alt for r in csv.DictReader(f) if r["mode"] in ("bus", "text")
                    for group in parse_keywords(r["keywords"]) for alt in group]
    rows = []
    with zipfile.ZipFile(local) as z:
        for k, line in enumerate(z.read("train/train_gt.txt").decode("utf-8").splitlines()):
            name, _, word = line.partition("\t")
            # Some labels type the letter ர் as the look-alike vowel sign ா + dot; write it properly.
            word = word.strip().replace("\u0bbe\u0bcd", "\u0bb0\u0bcd")
            if not word or any(contains(norm(word), alt) for alt in held_out):
                continue
            rel = f"images/text/tamil_word_{k:04d}.jpg"
            save_photo(z.read(f"train/{name}"), rel)
            rows.append({"image_path": rel, "mode": "text", "question": "", "expected_answer": word,
                         "keywords": word, "notes": f"IndicSTR12-Tamil; word crop; photo={Path(name).name.split('_')[0]}"})
    return rows


def scene(n):
    per_page, pages = 30, max(1, n // 30)

    def page(p):
        url = f"{VIZWIZ_ROWS}&offset={p * VIZWIZ_TOTAL // pages}&length={per_page}"
        rows = []
        for item in json.loads(get(url)[0])["rows"]:
            r = item["row"]
            rel = f"images/scene/vizwiz_{r['image_id']}.jpg"
            if not (OUT / rel).exists():
                save_photo(get(r["image"]["src"])[0], rel)
            bad = "quality issues are too severe" in r["caption"].lower()
            answer = "Not sure, the photo is not clear. Please take it again." if bad else r["caption"].strip()
            rows.append({"image_path": rel, "mode": "scene", "question": "", "expected_answer": answer,
                         "keywords": "not sure|not clear" if bad else "",
                         "notes": f"VizWiz-Captions val; text_in_photo={r['text_detected']}"})
        return rows

    with ThreadPoolExecutor(4) as pool:
        found = [r for rows in pool.map(page, range(pages)) for r in rows]
    return list({r["image_path"]: r for r in found}.values())  # one row per photo


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--parts", default="currency,currency_old_new,text,scene")
    ap.add_argument("--notes", type=int, default=45, help="photos per note value")
    ap.add_argument("--scenes", type=int, default=300)
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    for part in args.parts.split(","):
        rows = {"currency": lambda: currency(args.notes), "currency_old_new": lambda: currency_old_new(args.notes),
                "text": text, "scene": lambda: scene(args.scenes)}[part]()
        with open(OUT / f"labels_{part}.csv", "w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=FIELDS)
            w.writeheader()
            w.writerows(rows)
        print(f"{part}: {len(rows)} photos -> {OUT / f'labels_{part}.csv'}", flush=True)


if __name__ == "__main__":
    main()
