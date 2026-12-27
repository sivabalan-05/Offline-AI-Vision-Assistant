"""Self-test for ml/ocr/place_match.py. Run: python ml/tests/test_place_match.py"""

import sys
import time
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

# Towns that look alike. The wrong town is worse than silence: a blind person would take the wrong bus
assert names("NELLORE") == ["Nellore"], "not Vellore"
assert names("MANGALORE") == ["Mangaluru"], "not Bangalore"
assert names("பெரம்பலூர்") == ["Perambalur"], "not Perambur"
assert names("திருப்பத்தூர்") == ["Tiruppattur"], "not Tiruppur"
assert names("கூடலூர்") == ["Gudalur"], "not Cuddalore, which is கடலூர்"
assert names("கண்ணூர்") == ["Kannur"], "not Ennore, which is எண்ணூர்"
assert names("பட்டுக்கோட்டை") == ["Pattukkottai"], "not Pudukkottai"
assert names("Malappuram") == ["Malappuram"], "not Mamallapuram"

# The long list (data/town_names.csv): with so many names, a near miss needs more care than in the hand-made list
assert m.find("குன்னூர்")[0]["sure"], "every letter right: sure"
assert names("மேட்டுர்") == ["Mettur"] and m.find("மேட்டுர்")[0]["sure"], "short and long u look the same to the OCR"
assert names("குன்ூர்.") == ["Coonoor"] and not m.find("குன்ூர்.")[0]["sure"], "one letter missing: only a maybe"
assert names("Shoranur") == [], "a town that is in no list is not Shorapur (0.88)"
assert names("கோவை - கோபி") == ["Coimbatore", "Gobichettipalayam"], "short names, as painted on the buses"
assert names("ஆத்தூர் தேனி") == ["Attur", "Theni"], "names without the explanation '(சேலம்)' that the source adds"

# With hundreds of names it still has to be quick
start = time.time()
m.find("தமிழ்நாடு அரசுப்பேருந்து விழுப்புரம் ALL BYPASS EXPRESS மதுரவாயல் காஞ்சிபுரம் ASHOK LEYLAND TN 21 N 1315")
assert time.time() - start < 1, "a full board is matched within a second"
print("ALL CHECKS PASSED")
