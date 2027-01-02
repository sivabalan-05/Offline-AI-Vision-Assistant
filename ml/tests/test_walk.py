"""Self-test of the path check of Walk (ml/walk/path.py) on artificial streets with known distances, without the models.
The same cases are in app/test/walk_test.dart. Usage: python ml/tests/test_walk.py
"""

import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "walk"))
from path import look, rays  # noqa: E402

HIGH, WIDE, FOCAL = 112, 63, 84  # a small phone picture


def street(phone=1.3, lean=10, factor=1, box=None):
    """Distances on a flat ground, seen from `phone` metres, leaning forward `lean` degrees. A model that is wrong by `factor`.
    box = (metres ahead, left, right, bottom, top): an upright board in the way."""
    x, y = rays((HIGH, WIDE), FOCAL)
    s, c = math.sin(math.radians(lean)), math.cos(math.radians(lean))
    down, ahead = y * c + s, c - y * s  # of each ray, in the directions of the world
    depth = np.where(down > 0, phone / np.maximum(down, 1e-9), 0)
    depth[depth > 60] = 0
    if box:
        far, left, right, bottom, top = box
        t = far / np.maximum(ahead, 1e-9)
        high = phone - t * down
        hit = (x * t > left) & (x * t < right) & (high > bottom) & (high < top) & ((depth == 0) | (t < depth))
        depth = np.where(hit, t, depth)
    return depth * factor


WALL = (1.0, -5, 5, 0, 4)
CASES = {
    "a free street": (street(), None, True),
    "a pole": (street(box=(2, -0.1, 0.1, 0, 3)), 2, True),
    "a pole beside the way": (street(box=(2, 0.6, 0.8, 0, 3)), None, True),
    "a low step is not seen": (street(box=(2, -1, 1, 0, 0.15)), None, True),
    "a branch at the head": (street(box=(2, -1, 1, 1.5, 1.9)), 2, True),
    "a roof above the head": (street(box=(2, -1, 1, 2.2, 3)), None, True),
    "a thing smaller than a hand": (street(box=(2, -0.04, 0.04, 1, 1.1)), None, True),
    "the model says everything is a quarter too far": (street(factor=1.25, box=(2, -0.3, 0.3, 0, 1.7)), 2, True),
    "the phone leans a lot": (street(lean=35, box=(1.5, -0.3, 0.3, 0, 1)), 1.5, True),
    "a wall fills the picture": (street(lean=0, box=WALL), 1, False),
    "looking down on a table is not the ground": (street(phone=0.5, lean=40), None, False),
    "nothing at all": (np.zeros((HIGH, WIDE)), None, False),
}

if __name__ == "__main__":
    wrong = 0
    for name, (depth, metres, ground) in CASES.items():
        found = look(depth, FOCAL)
        good = (found.ahead is None) == (metres is None) and (metres is None or abs(found.ahead - metres) < 0.15)
        good = good and (found.ground is not None) == ground
        wrong += not good
        print("ok  " if good else "WRONG", name, "->", found.ahead and round(found.ahead, 2), "ground" if found.ground else "no ground")
    print("ALL CHECKS PASSED" if not wrong else f"{wrong} CHECKS FAILED")
    sys.exit(bool(wrong))
