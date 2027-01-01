"""Self-test for ml/ocr/expiry.py and the order of lines in ml/ocr/read_medicine.py. No photo needed.

Run: python ml/tests/test_medicine_reading.py
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ocr"))
from expiry import find_expiry  # noqa: E402
from medicine_match import MedicineMatcher  # noqa: E402
from read_medicine import Line, answer_from, in_order  # noqa: E402


def check(texts, want, why, score=0.95):
    got = find_expiry([(text, score) for text in texts])
    assert got == want, f"{why}: {got}"


check(["MFG.JUL.2024", "EXP.JUN.2027"], (2027, 6), "after EXP")
check(["MFG.DT.NOV 2020 EXP.DT.APR2021"], (2021, 4), "both in one line")
check(["EXP. 12/26"], (2026, 12), "short year")
check(["EXP 30/06/2027"], (2027, 6), "with the day")
check(["EXP 05/06/2027"], (2027, 6), "in India the day comes first")
check(["EXP 05-12-27"], (2027, 12), "day, month and a short year")
check(["EXP 06/30/2027"], (2027, 6), "the American way")
check(["MEG.", "08/2026", "EXP.", "08/2029"], (2029, 8), "the later of two dates")
check(["MFG, AUG 2026", "EXD, AUG 2020"], None, "the later date is when it was made")
check(["08.2027", "05.2027"], None, "two strips in one photo")
check(["EXP 05/2026", "05/2028"], None, "a later date stands somewhere else")
check(["EXP 05/2026", "EXP 06/2026"], None, "two expiry dates")
check(["JUN.2027"], None, "one date alone can be either")
check(["EXP.JUN.2027"], None, "the OCR is not sure", score=0.89)
check(["B.No. 4407", "M.L. 25/12"], None, "a licence number")
check([], None, "no text")

lines = in_order([Line("d", 1, 2, (0, 0)), Line("b", 1, 0, (12, 90)), Line("c", 1, 0, (60, 5)), Line("a", 1, 0, (15, 10))])
assert "".join(line.text for line in lines) == "abcd", "upright lines first, and the left one first in a line"

strip = [Line("Eldoper", 0.99, 0, (0, 0)), Line("Loperamide Capsules IP", 0.98, 0, (50, 0)), Line("EXP.OCT.2029", 0.97, 1, (0, 0))]
assert answer_from(strip, MedicineMatcher()) == {"brand": "Eldoper", "ingredients": ["Loperamide"], "sure": True, "expiry": (2029, 10)}
print("ALL CHECKS PASSED")
