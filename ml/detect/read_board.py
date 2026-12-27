"""Bus mode from start to end: find the route boards, cut them out, read them, keep the route number and the known places.

The OCR (PaddleOCR PP-OCRv5 mobile, Tamil + English) reads small or turned text badly when it gets the whole photo, and it also
reads number plates and adverts. On the cut-out the text is large, and there is nothing else to read.

Usage: python ml/detect/read_board.py photo.jpg     ->  prints what the app would say
"""

import os
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps

sys.path.append(str(Path(__file__).resolve().parents[1] / "ocr"))
from find_board import BoardFinder, cut_out  # noqa: E402
from place_match import PlaceMatcher  # noqa: E402

SURE_TEXT = 0.7  # OCR texts with a lower score are dropped
PLATE = re.compile(r"\b[A-Z]{2}[\s.\-]*\d{1,2}\b[\s.\-]*(?:[A-Z]{1,3}[\s.\-]*)?(?:\d{4}\b)?")  # number plate: TN 21 N 1082
ROUTE = re.compile(r"(?<![\w.:])[A-Z]?\d{1,3}[A-Z]{0,2}(?![\w.:]|\s*\d)")                      # 157, 21G, T60, but not 3.33


def load_ocr():
    os.environ.setdefault("PADDLE_PDX_DISABLE_MODEL_SOURCE_CHECK", "True")
    from paddleocr import PaddleOCR  # slow to load, so only when it is needed
    return PaddleOCR(text_detection_model_name="PP-OCRv5_mobile_det", text_recognition_model_name="ta_PP-OCRv5_mobile_rec",
                     use_doc_orientation_classify=False, use_doc_unwarping=False, use_textline_orientation=False)


def read_texts(ocr, picture):
    """All texts in the picture as (text, height of the letters in pixels), in reading order."""
    texts = []
    for page in ocr.predict(np.array(picture)[:, :, ::-1].copy()):  # the OCR wants blue first
        for text, score, corners in zip(page["rec_texts"], page["rec_scores"], page["rec_polys"]):
            if score >= SURE_TEXT:
                texts.append((text, float(np.linalg.norm(np.subtract(corners[0], corners[3])))))
    return texts


def route_number(texts):
    """The largest text that looks like a route number, or "" if there is none."""
    found = [(height, number) for text, height in texts for number in ROUTE.findall(PLATE.sub(" ", text.upper()))]
    return max(found, key=lambda item: item[0])[1] if found else ""


def read_bus(photo, finder, ocr, places):
    """(route number, English names of the places) from all boards of the photo."""
    texts = [text for board in finder.find(photo) for text in read_texts(ocr, cut_out(photo, board))]
    return route_number(texts), [place["english"] for place in places.find(" ".join(text for text, _ in texts))]


def main():
    finder, ocr, places = BoardFinder(), load_ocr(), PlaceMatcher()
    for path in sys.argv[1:]:
        number, names = read_bus(ImageOps.exif_transpose(Image.open(path)).convert("RGB"), finder, ocr, places)
        print(f"{Path(path).name}: route {number or 'not found'}, places {', '.join(names) or 'not found'}")


if __name__ == "__main__":
    main()
