"""Self-test for ml/ocr/place_match.py. Run: python ml/tests/test_place_match.py"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ocr"))
from place_match import PlaceMatcher  # noqa: E402

m = PlaceMatcher()


def names(text):
    return [x["english"] for x in m.find(text)]


assert names("கடலூர்") == ["Cuddalore"], "exact Tamil name"
assert names("CUDDALORE") == ["Cuddalore"], "capital letters"
assert names("Tiruchirappalli") == ["Trichy"], "other spelling gives the main name"
assert names("21G தாமிபர்ம்") == ["Tambaram"], "two wrong letters are corrected"
assert names("கடலூர்-சேலம்") == ["Cuddalore", "Salem"], "two places, in reading order"
assert names("புதிய பேருந்து நிலையம்") == ["New Bus Stand"], "longest name wins"
assert names("ASHOK LEYLAND 2388") == [], "unrelated words give nothing"
assert names("Nehru Nagar") == [], "short word Nagar is not T. Nagar"
assert names("Kovil Street") == [], "Kovil (temple) is not Kovai"
assert names("தபால் நிலையம்") == [], "post office is not railway station"
assert m.find("CUDDALORE")[0]["sure"], "exact match is sure"
assert not m.find("தாமிபர்ம்")[0]["sure"], "0.82 is only a maybe"
assert names("") == [], "empty text"
print("ALL CHECKS PASSED")
