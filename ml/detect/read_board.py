"""Bus mode from start to end: find the route boards, cut them out, read them, keep the route number and the known places.

The OCR (PaddleOCR PP-OCRv5 mobile, Tamil + English) reads small or turned text badly when it gets the whole photo, and it also
reads number plates and adverts. On the cut-out the text is large, and there is nothing else to read.

Usage: python ml/detect/read_board.py photo.jpg     ->  prints what the app would say
"""

import difflib
import os
import re
import sys
from pathlib import Path
from typing import NamedTuple

import numpy as np
from PIL import Image, ImageOps

sys.path.append(str(Path(__file__).resolve().parents[1] / "ocr"))
from find_board import BoardFinder, cut_out  # noqa: E402
from place_match import PlaceMatcher, clean  # noqa: E402

SURE_TEXT = 0.7     # OCR texts with a lower score are dropped
SURE_NUMBER = 0.97  # a route number needs more: on 21 training and validation photos this keeps 10 of 13 right and none of 8 wrong ones
PLATE = re.compile(r"\b[A-Z]{2}[\s.\-]*\d{1,2}\b[\s.\-]*(?:[A-Z]{1,3}[\s.\-]*)?(?:\d{4}\b)?")  # number plate: TN 21 N 1082
ROUTE = re.compile(r"(?<![\w.:])[A-Z]?\d{1,3}[A-Z]{0,2}(?![\w.:]|\s*\d)")                      # 157, 21G, T60, but not 3.33

# The company name on a bus: "Government Bus", "Transport Corporation". It is followed by the town of the head office.
COMPANY = [clean(name) for name in ("அரசுப்பேருந்து", "போக்குவரத்துக் கழகம்")]
OTHER_BUSES = [clean(name) for name in ("விரைவுப்பேருந்து", "சொகுசுப்பேருந்து", "மாநகரப்பேருந்து")]  # express, deluxe, city bus
COMPANY_SHORT = re.compile(r"கழகம்|TNSTC|SETC|CORPORATION")
COMPANY_LIKE = 0.8  # the OCR gets some letters wrong


class Text(NamedTuple):
    text: str
    height: float = 0           # of the letters, in pixels
    box: tuple = (0, 0, 0, 0)   # left, top, right, bottom
    score: float = 1            # how sure the OCR is, 0 to 1


def load_ocr():
    os.environ.setdefault("PADDLE_PDX_DISABLE_MODEL_SOURCE_CHECK", "True")
    from paddleocr import PaddleOCR  # slow to load, so only when it is needed
    return PaddleOCR(text_detection_model_name="PP-OCRv5_mobile_det", text_recognition_model_name="ta_PP-OCRv5_mobile_rec",
                     use_doc_orientation_classify=False, use_doc_unwarping=False, use_textline_orientation=False)


def read_texts(ocr, picture):
    """All texts in the picture except the company name, in reading order."""
    texts = []
    for page in ocr.predict(np.array(picture)[:, :, ::-1].copy()):  # the OCR wants blue first
        for text, score, corners in zip(page["rec_texts"], page["rec_scores"], page["rec_polys"]):
            if score >= SURE_TEXT:
                xs, ys = np.transpose(corners).tolist()
                height = float(np.linalg.norm(np.subtract(corners[0], corners[3])))
                texts.append(Text(text, height, (min(xs), min(ys), max(xs), max(ys)), score))
    return without_company(texts)


def likeness(name, text):
    """How much the most similar piece of the text looks like the name, from 0 to 1."""
    pieces = [text[i:i + len(name)] for i in range(max(1, len(text) - len(name) + 1))]
    return max(difflib.SequenceMatcher(None, name, piece, autojunk=False).ratio() for piece in pieces)


def names_company(text):
    """Is this the name of the bus company, and not only "express bus"?"""
    if COMPANY_SHORT.search(text.upper()):
        return True
    letters = clean(text)
    like = max(likeness(name, letters) for name in COMPANY)
    return like >= COMPANY_LIKE and like > max(likeness(name, letters) for name in OTHER_BUSES)


def without_company(texts):
    """Leaves out the company name and the words right beside it: the town there is the head office, not where the bus goes.
    A neighbour with a digit stays, it may be the route number."""
    company = {i for i, item in enumerate(texts) if names_company(item.text)}
    todo = list(company)
    while todo:
        _, height, (left, top, right, bottom), _ = texts[todo.pop()]
        for i, (text, _, box, _) in enumerate(texts):
            gap = max(box[0] - right, left - box[2])
            level = abs((box[1] + box[3]) - (top + bottom)) / 2
            if i not in company and gap < 2 * height and level < height / 2 and not re.search(r"\d", text):
                company.add(i)
                todo.append(i)
    return [text for i, text in enumerate(texts) if i not in company]


def route_number(texts):
    """The largest text that looks like a route number, or "" if there is none or the OCR is not sure enough of it."""
    found = [(item.height, item.score, number) for item in texts for number in ROUTE.findall(PLATE.sub(" ", item.text.upper()))]
    _, score, number = max(found, key=lambda item: item[0], default=(0, 0, ""))
    return number if score >= SURE_NUMBER else ""


def read_bus(photo, finder, ocr, places):
    """(route number, English names of the places) from all boards of the photo."""
    texts = [text for board in finder.find(photo) for text in read_texts(ocr, cut_out(photo, board))]
    return route_number(texts), [place["english"] for place in places.find(" ".join(item.text for item in texts))]


def main():
    finder, ocr, places = BoardFinder(), load_ocr(), PlaceMatcher()
    for path in sys.argv[1:]:
        number, names = read_bus(ImageOps.exif_transpose(Image.open(path)).convert("RGB"), finder, ocr, places)
        print(f"{Path(path).name}: route {number or 'not found'}, places {', '.join(names) or 'not found'}")


if __name__ == "__main__":
    main()
