"""How good are the warnings of Walk? Compares what the app saw (app/tool/walk_check_test.dart) with measured distances.

The pictures are from SANPO (Google, CC BY 4.0): people walking with a camera on the chest that also measures distances. For each picture
NAME.jpg there is NAME.npz with these distances. They are not in git.

Usage: python ml/walk/score_walk.py folder/with/pictures file/from/the/app.csv
"""

import csv
import sys
from pathlib import Path

import numpy as np
from path import look

LENS = 1935 / 2208  # focal length of this camera, compared with the width of its picture
NEAR = 3.0  # the app warns below this
GROUPS = ((0, 1.5), (1.5, 2.5), (2.5, 3.5), (3.5, 4.5), (4.5, 100))  # 99 = nothing within 6 m


def measured(file):
    """The nearest obstacle in the same upright part of the picture that the app looks at."""
    raw = np.load(file)["raw"].tobytes()
    depth = np.frombuffer(raw[4:], "<f2").reshape(720, 1280).astype("f4")
    wide = round(720 * 252 / 448)
    left = (1280 - wide) // 2
    found = look(depth[::2, left : left + wide : 2], LENS * 1280 / 2, correct=False)
    return found.ahead if found.ahead is not None else 99


if __name__ == "__main__":
    folder, rows = Path(sys.argv[1]), list(csv.DictReader(open(sys.argv[2], encoding="utf-8")))
    true = np.array([measured(folder / f"{row['picture']}.npz") for row in rows])
    app = np.array([float(row["metres"] or 99) for row in rows])
    unknown = np.array([row["unknown"] == "true" for row in rows])
    print(f"{len(rows)} pictures, way not recognised in {unknown.sum()}")
    for low, high in GROUPS:
        here = (true >= low) & (true < high)
        both = here & (app < 99)
        off = f", usually {np.median(np.abs(app - true)[both]):.2f} m off" if high < 99 and both.any() else ""
        print(f"  nearest thing at {low}-{high} m: {here.sum():3d} pictures, seen within {NEAR} m: {(here & (app < NEAR)).sum():3d}{off}")
    if "-v" in sys.argv:
        for row, t in zip(rows, true, strict=True):
            if t < NEAR or row["said"] or float(row["metres"] or 99) < NEAR:
                print(f"{row['picture'][:6]} {row['picture'][-6:]} true {t:5.2f} app {row['metres'] or '-':>5} {row['touch']:5} {row['said']}")
