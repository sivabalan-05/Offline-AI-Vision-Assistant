"""Everything the app needs to read buses: the three models and the lists of letters, places and company names.

Usage: python ml/detect/export_app.py [folder with the two OCR models as .onnx]
Writes app/assets/bus/bus.json and copies the models to app/assets/models/ (add new ones with git add -f, see app/README.md).

The OCR models are PaddleOCR's own (Apache 2.0). They were changed to ONNX, without any training, like this:
    paddle2onnx.export("inference.json", "inference.pdiparams", "name.onnx", opset_version=17)
"""

import json
import shutil
import sys
from pathlib import Path

import yaml

sys.path.append(str(Path(__file__).resolve().parents[1] / "ocr"))
from find_board import MODEL  # noqa: E402
from place_match import PlaceMatcher  # noqa: E402
from read_board import COMPANY, COMPANY_SHORT, OTHER_BUSES  # noqa: E402

ASSETS = Path(__file__).resolve().parents[2] / "app" / "assets"
OCR = Path.home() / ".paddlex" / "official_models"
NAMES = {"PP-OCRv5_mobile_det": "ocr_find", "ta_PP-OCRv5_mobile_rec": "ocr_read_ta"}


def lists():
    letters = yaml.safe_load((OCR / "ta_PP-OCRv5_mobile_rec" / "inference.yml").read_text(encoding="utf-8"))
    places = {}
    for spelling, row in PlaceMatcher().names:
        place = places.setdefault(id(row), {"english": row["english"], "tamil": row["tamil"], "needed": row["maybe_from"], "spellings": []})
        place["spellings"].append(spelling)
    return {"letters": [str(letter) for letter in letters["PostProcess"]["character_dict"]], "company": COMPANY,
            "company_short": COMPANY_SHORT.pattern.split("|"), "other_buses": OTHER_BUSES, "places": list(places.values())}


def main():
    (ASSETS / "bus").mkdir(exist_ok=True)
    (ASSETS / "bus" / "bus.json").write_text(json.dumps(lists(), ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    shutil.copy(MODEL, ASSETS / "models" / MODEL.name)
    if len(sys.argv) > 1:
        for name, short in NAMES.items():
            shutil.copy(Path(sys.argv[1]) / f"{name}.onnx", ASSETS / "models" / f"{short}.onnx")
    for file in sorted([*(ASSETS / "bus").iterdir(), *(ASSETS / "models").iterdir()]):
        print(file.relative_to(ASSETS), f"{file.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
