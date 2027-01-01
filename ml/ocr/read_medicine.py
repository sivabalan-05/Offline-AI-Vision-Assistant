"""Medicine mode from start to end: find the lines of text on a strip or box, read them, pick out the name and the expiry date.

A strip can lie in any direction, and its expiry stamp is often turned. The line finder misses lines that stand upright, so it
looks twice: at the photo and at the photo turned by a quarter. A line that the OCR is not sure of is read again upside down, and
the better reading counts. On 32 strips two looks gave almost the same names as four (25 or 26 right), with a third less work.

Both models are the files of the app (app/assets/models/ocr_find.onnx and ocr_read_ta.onnx, PaddleOCR PP-OCRv5 mobile).

Usage: python ml/ocr/read_medicine.py photo.jpg     ->  prints what the app would say
"""

import json
import sys
from collections import Counter
from pathlib import Path
from typing import NamedTuple

import cv2
import numpy as np
import onnxruntime
from PIL import Image, ImageOps

from expiry import find_expiry
from medicine_match import MedicineMatcher

ASSETS = Path(__file__).resolve().parents[2] / "app" / "assets"
LONG_SIDE = 1600  # pixels; all our test photos have this size
SURE_TEXT = 0.7   # OCR texts with a lower score are dropped
SURE_TURN = 0.95  # with this score the line is not read a second time, the other way round
SAME_LINE = 10    # pixels


class Line(NamedTuple):
    text: str
    score: float
    turn: int     # how the text lies: 0 upright, 1 reads downwards, 2 upside down, 3 reads upwards
    place: tuple  # (down, along) in the direction of reading
    corners: tuple = ()  # the four corners as (along, down): top left, top right, bottom right, bottom left


def load(name, threads):
    options = onnxruntime.SessionOptions()
    options.intra_op_num_threads = threads  # 0 = as many as it likes
    options.log_severity_level = 3
    return onnxruntime.InferenceSession(str(ASSETS / "models" / f"{name}.onnx"), options, providers=["CPUExecutionProvider"])


class LineFinder:
    """Finds the lines of text in a picture."""

    def __init__(self, threads=0):
        from paddlex.inference.models.text_detection.processors import DBPostProcess  # slow to load
        self.model = load("ocr_find", threads)
        self.boxes = DBPostProcess(thresh=0.3, box_thresh=0.6, unclip_ratio=1.5)  # the limits that belong to this model

    def find(self, picture):
        """The four corners of each line: top left, top right, bottom right, bottom left."""
        high, wide = picture.shape[:2]
        size = [max(32, round(side / 32) * 32) for side in (wide, high)]  # the sides must be multiples of 32
        values = (cv2.resize(picture, size) / 255 - [0.485, 0.456, 0.406]) / [0.229, 0.224, 0.225]
        answer = self.model.run(None, {self.model.get_inputs()[0].name: values.transpose(2, 0, 1)[None].astype("float32")})
        (boxes,), _ = self.boxes(answer, [(high, wide, size[1] / high, size[0] / wide)])
        return [np.float32(box) for box in boxes]


class LineReader:
    """Reads one straight strip of text."""

    def __init__(self, threads=0):
        self.model = load("ocr_read_ta", threads)
        self.letters = json.loads((ASSETS / "bus" / "bus.json").read_text(encoding="utf-8"))["letters"] + [" "]

    def read(self, picture):
        """(text, score from 0 to 1)"""
        high, wide = picture.shape[:2]
        text = min(3200, int(np.ceil(48 * wide / high)))
        values = np.zeros((1, 3, 48, max(320, text)), "float32")  # the rest of the strip stays grey (0)
        values[0, :, :, :text] = (cv2.resize(picture, (text, 48)) / 127.5 - 1).transpose(2, 0, 1)
        steps = self.model.run(None, {self.model.get_inputs()[0].name: values})[0][0]
        best = steps.argmax(1)  # at each step one letter, or 0 for "no new letter"
        new = (best > 0) & (best != np.append(0, best[:-1]))
        return "".join(self.letters[i - 1] for i in best[new]), float(steps.max(1)[new].mean()) if new.any() else 0.0


def open_photo(path):
    picture = ImageOps.exif_transpose(Image.open(path)).convert("RGB")
    picture.thumbnail((LONG_SIDE, LONG_SIDE))
    return np.array(picture)[:, :, ::-1].copy()  # the OCR wants blue first


def strip(picture, corners):
    """The part inside the four corners as a straight strip. The first corner becomes the top left one."""
    a, b, _, d = corners
    size = max(1, int(np.linalg.norm(a - b))), max(1, int(np.linalg.norm(a - d)))
    goal = np.float32([[0, 0], [size[0], 0], size, [0, size[1]]])
    turn = cv2.getPerspectiveTransform(np.float32(corners), goal)
    return cv2.warpPerspective(picture, turn, size, flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)


def in_order(lines):
    """Text by text as a person reads: first all upright lines, then the turned ones; in each, top to bottom, left to right."""
    lines = sorted(lines, key=lambda line: (line.turn, line.place))
    for i in range(1, len(lines)):
        for j in range(i, 0, -1):
            a, b = lines[j - 1], lines[j]
            if a.turn != b.turn or b.place[0] - a.place[0] >= SAME_LINE or b.place[1] >= a.place[1]:
                break
            lines[j - 1], lines[j] = b, a
    return lines


def read_lines(finder, reader, picture, looks=(0, 1)):
    lines, seen = [], Counter()  # seen: how many texts lie in each direction
    for look in looks:
        turned = np.rot90(picture, look).copy()  # 1: a quarter to the left, so text that reads downwards becomes level
        for box in finder.find(turned):
            if np.linalg.norm(box[0] - box[3]) >= 1.5 * np.linalg.norm(box[0] - box[1]):
                continue  # this line stands upright: the other look sees it level
            best = ("", 0, 0)
            for half in sorted((0, 2), key=lambda half: -seen[look + half]):  # first the direction that most texts have
                text, score = reader.read(strip(turned, np.roll(box, -half, axis=0)))
                if score > best[1]:
                    best = (text, score, half)
                if score >= SURE_TURN:
                    break
            text, score, half = best
            if text.strip() and score >= SURE_TEXT:
                seen[look + half] += 1
                corners = (np.roll(box, -half, axis=0) * (1 if half == 0 else -1)).tolist()  # upside down: count from the other end
                lines.append(Line(text, score, look + half, tuple(corners[0][::-1]), tuple(map(tuple, corners))))
    return in_order(lines)


def answer_from(lines, matcher):
    """{'brand', 'ingredients', 'sure', 'expiry'}; expiry is (year, month) or None."""
    answer = matcher.find("\n".join(line.text for line in lines))
    return {**answer, "expiry": find_expiry([(line.text, line.score) for line in lines])}


if __name__ == "__main__":
    print(answer_from(read_lines(LineFinder(), LineReader(), open_photo(sys.argv[1])), MedicineMatcher()))
