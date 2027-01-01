"""Read mode from start to end: read a sign, a notice or a page, and put the texts in the order in which they are said.

1. The same line finder and reader as for medicines (read_medicine.py). First the photo as it is; only if nothing sure is found,
   the photo turned by a quarter.
2. Only sure texts are kept: a score of 0.92 for Tamil and 0.95 for English. On 30 signs 3 of 106 and 4 of 119 such texts were
   wrong; below these limits it was every third one. Hindi and other scripts are not known to the OCR and give low scores.
3. Words side by side become a row, rows under each other become a block. The block with the largest letters is said first:
   on a sign that is the name or the warning. Very small print is left out.

Usage: python ml/ocr/read_text.py photo.jpg     ->  prints what the app would say
"""

import sys
from collections import Counter
from statistics import median

import numpy as np

from place_match import clean, is_tamil
from read_medicine import LineFinder, LineReader, open_photo, read_lines

SURE_TAMIL, SURE_ENGLISH = 0.92, 0.95
SAME_SIZE = 2.0   # texts in one row or block: the letters of one are at most so many times larger
WORD_GAP = 1.0    # largest gap between two words in a row, in letter heights
ROW_GAP = 1.0     # largest gap between two rows in a block, in letter heights
SMALL = 0.25      # rows with letters smaller than this part of the largest ones are left out


class Box:
    """A text, a row or a block with its place. `high` is the height of its letters."""

    def __init__(self, text, left, top, right, bottom, high=None):
        self.text, self.left, self.top, self.right, self.bottom = text, left, top, right, bottom
        self.high = high or bottom - top

    def add(self, other, between, high):
        self.text += between + other.text
        self.left, self.top = min(self.left, other.left), min(self.top, other.top)
        self.right, self.bottom = max(self.right, other.right), max(self.bottom, other.bottom)
        self.high = high


def has_word(line):
    """A single letter is usually a stain or a part of a picture. A single digit can matter: "To carry 4 tonnes"."""
    letters = clean(line.text)
    return len(letters) > 1 or letters.isdigit()


def is_sure(line):
    return has_word(line) and line.score >= (SURE_TAMIL if is_tamil(line.text) else SURE_ENGLISH)


def level_boxes(lines):
    """The texts as level boxes: if the sign leans in the photo, all places are turned by the middle angle of the texts."""
    points = [np.array(line.corners) for line in lines]
    lean = median(float(np.arctan2(*(p[1] - p[0])[::-1])) for p in points)
    turn = np.array([[np.cos(lean), -np.sin(lean)], [np.sin(lean), np.cos(lean)]])
    boxes = []
    for line, p in zip(lines, points):
        middle, wide, high = p.mean(0) @ turn, np.linalg.norm(p[1] - p[0]), np.linalg.norm(p[3] - p[0])
        (x, y), w, h = middle.tolist(), float(wide) / 2, float(high) / 2
        boxes.append(Box(line.text.strip(), x - w, y - h, x + w, y + h))
    return boxes


def same_size(a, b):
    return max(a.high, b.high) <= SAME_SIZE * min(a.high, b.high)


def rows_from(boxes):
    """Joins words that stand side by side."""
    rows = []
    for box in sorted(boxes, key=lambda b: b.left):
        for row in rows:
            level = abs((row.top + row.bottom) - (box.top + box.bottom)) / 2 < 0.5 * min(row.high, box.high)
            if level and same_size(row, box) and box.left - row.right < WORD_GAP * max(row.high, box.high):
                row.add(box, " ", max(row.high, box.high))
                break
        else:
            rows.append(box)
    return rows


def blocks_from(rows):
    """Joins rows that stand under each other. Returns lists of rows, the one with the largest letters first."""
    blocks = []
    for row in sorted(rows, key=lambda r: r.top):
        for block in blocks:
            last = block[-1]
            under = row.top - last.bottom < ROW_GAP * max(row.high, last.high)
            if under and same_size(last, row) and min(last.right, row.right) > max(last.left, row.left):
                block.append(row)
                break
        else:
            blocks.append([row])
    return sorted(blocks, key=lambda block: -max(row.high for row in block))


def arrange(lines):
    """(rows in the order in which they are said, is something large missing?)"""
    if not lines:
        return [], False
    sure = [line for line in lines if is_sure(line)]
    if not sure:
        return [], True
    (turn, _), = Counter(line.turn for line in sure).most_common(1)  # texts that lie the other way round are mistakes
    lines = [line for line in lines if line.turn == turn]
    sure = [line for line in sure if line.turn == turn]
    rows = rows_from(level_boxes(sure))
    largest = max(row.high for row in rows)
    rows = [row for row in rows if row.high >= SMALL * largest]
    unsure = [line for line in lines if not is_sure(line) and has_word(line)]
    missing = any(box.high >= 0.5 * largest for box in (level_boxes(unsure) if unsure else []))
    return [row.text for block in blocks_from(rows) for row in block], missing


def read_text(finder, reader, picture):
    for look in (0, 1):
        rows, missing = arrange(read_lines(finder, reader, picture, looks=(look,)))
        if rows:
            return rows, missing
    return [], True


if __name__ == "__main__":
    said, missing = read_text(LineFinder(), LineReader(), open_photo(sys.argv[1]))
    print("\n".join(said) or "Not sure")
    if said and missing:
        print("(Some words are not clear)")
