"""Does cutting out the board help the reading? Reads the boards of the test photos and compares with what is written on them.

Three ways:  whole   the OCR gets the whole photo, as before
             found   it gets the boards that the detector found (this is the app)
             marked  it gets the boards that were marked by hand (the best a perfect detector could reach)

The truth is in data/bus_boards.csv, columns 'number' and 'places' (only the test photos have them).
Only places of data/place_names.csv can be found, so boards in Hindi, Kannada ... count for the number only.

Usage: python ml/detect/eval_reading.py whole      (1 to 2 minutes; the three ways can run side by side)
"""

import csv
import sys
from collections import Counter
from pathlib import Path

from PIL import Image

sys.path[:0] = [str(Path(__file__).resolve().parents[1] / folder) for folder in ("data", "ocr")]
from bus_boards import PHOTOS, ROOT, boxes, read_list  # noqa: E402
from find_board import BoardFinder, cut_out  # noqa: E402
from place_match import PlaceMatcher  # noqa: E402
from read_board import load_ocr, read_texts, route_number  # noqa: E402


def judge_number(truth, read):
    truth, read = truth.replace("-", "").upper(), read.replace("-", "").upper()
    if not truth and not read:
        return "nothing to read"
    return "right" if truth == read else "wrong" if read else "not found"


def judge_places(truth, read):
    """One right place is enough, but any place that is not on the board makes it wrong."""
    if not truth and not read:
        return "nothing to read"
    return "wrong" if read - truth else "right" if read else "not found"


def pictures(way, photo, row, finder):
    if way == "whole":
        return [photo]
    w, h = photo.size
    marked = [(l * w / 100, t * h / 100, r * w / 100, b * h / 100) for l, t, r, b in boxes(row["boards"])]
    return [cut_out(photo, board) for board in (marked if way == "marked" else finder.find(photo))]


def main():
    way = sys.argv[1]
    finder, ocr, places = BoardFinder() if way == "found" else None, load_ocr(), PlaceMatcher()
    names = lambda text: {place["english"] for place in places.find(text)}  # noqa: E731
    results = []
    for row in read_list():
        if row["part"] != "test" or not row["boards"]:
            continue
        photo = Image.open(PHOTOS / row["photo"]).convert("RGB")
        texts = [text for picture in pictures(way, photo, row, finder) for text in read_texts(ocr, picture)]
        number, found = route_number(texts), names(" / ".join(item.text for item in texts))
        truth = set().union(*(names(place) for place in row["places"].split(";")))
        results.append({"photo": row["photo"], "number": row["number"], "number_read": number, "number_result": judge_number(row["number"], number),
                        "places": "; ".join(sorted(truth)), "places_read": "; ".join(sorted(found)), "places_result": judge_places(truth, found),
                        "ocr": " / ".join(item.text for item in texts)})
    with open(ROOT / "results" / f"bus_reading_{way}.csv", "w", newline="", encoding="utf-8") as f:
        table = csv.DictWriter(f, list(results[0]))
        table.writeheader()
        table.writerows(results)
    for what in ("number", "places"):
        counts = Counter(result[f"{what}_result"] for result in results)
        print(f"{way:6} {what:6}: " + ", ".join(f"{counts[k]} {k}" for k in ("right", "wrong", "not found", "nothing to read")))


if __name__ == "__main__":
    main()
