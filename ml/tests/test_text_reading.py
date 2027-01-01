"""Self-test of the Read mode's order and limits (ml/ocr/read_text.py), without the OCR models.
The same cases are in app/test/text_test.dart. Usage: python ml/tests/test_text_reading.py
"""

import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ocr"))
from read_medicine import Line  # noqa: E402
from read_text import arrange  # noqa: E402


def line(text, x, y, wide, high, score=0.99, turn=0, lean=0):
    """A text whose top left corner is at (x, y). `lean` turns the whole photo by so many degrees."""
    c, s = math.cos(math.radians(lean)), math.sin(math.radians(lean))
    corners = [(a * c - b * s, a * s + b * c) for a, b in ((x, y), (x + wide, y), (x + wide, y + high), (x, y + high))]
    return Line(text, score, turn, corners[0][::-1], tuple(corners))


SIGN = [line("SH-163", 300, 0, 80, 20), line("ANIMALS", 320, 50, 200, 60), line("WILD", 200, 52, 100, 58), line("CROSSING", 210, 130, 250, 60)]
CASES = {
    "words become rows, the largest letters come first": (SIGN, (["WILD ANIMALS", "CROSSING", "SH-163"], False)),
    "a leaning sign": ([line(t.text, *t.corners[0], t.corners[1][0] - t.corners[0][0], t.corners[3][1] - t.corners[0][1], lean=12)
                        for t in SIGN], (["WILD ANIMALS", "CROSSING", "SH-163"], False)),
    "two columns are not mixed": ([line("one", 0, 0, 100, 30), line("two", 0, 40, 100, 30), line("three", 200, 0, 100, 30),
                                   line("four", 200, 40, 100, 30)], (["one", "two", "three", "four"], False)),
    "an unsure word is not said": ([line("PUSH", 0, 0, 100, 40), line("DOOR", 0, 60, 100, 40, score=0.94)], (["PUSH"], True)),
    "Tamil may be a little less sure": ([line("\u0b95\u0b9f\u0bc8", 0, 0, 100, 40, score=0.93)], (["\u0b95\u0b9f\u0bc8"], False)),
    "a single letter is left out, a single digit is not": ([line("4", 0, 0, 20, 40), line("B", 300, 0, 20, 40)], (["4"], False)),
    "very small print is left out": ([line("EXIT", 0, 0, 200, 100), line("printed in Chennai", 0, 300, 100, 15)], (["EXIT"], False)),
    "text the other way round is a mistake": ([line("NO HORN", 0, 0, 200, 40), line("ENTRY", 0, 50, 200, 40), line("OHON", 0, 99, 80, 40, turn=2)],
                                              (["NO HORN", "ENTRY"], False)),
    "nothing sure": ([line("GOT", 0, 0, 90, 90, score=0.6)], ([], True)),
    "no text": ([], ([], False)),
}

if __name__ == "__main__":
    wrong = 0
    for name, (lines, expected) in CASES.items():
        answer = arrange(lines)
        if answer != expected:
            wrong += 1
            print(f"WRONG: {name}: {answer}, expected {expected}")
    print(f"{wrong} CHECKS FAILED" if wrong else "ALL CHECKS PASSED")
    sys.exit(wrong > 0)
