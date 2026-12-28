"""Self-test for the bus board detector: ml/data/bus_boards.py and the scripts in ml/detect/. No trained model needed.

Run: python ml/tests/test_bus_boards.py
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path[:0] = [str(Path(__file__).resolve().parents[1] / folder) for folder in ("detect", "data")]
from bus_boards import part_of, problems, read_list, yolo_lines  # noqa: E402
from eval_boards import average_precision, best_limit, hits  # noqa: E402
from eval_reading import judge_number, judge_places  # noqa: E402
from find_board import BoardFinder, cut_out, overlap, to_square  # noqa: E402
from read_board import Text, names_company, route_number, without_company  # noqa: E402


class FakeModel:
    """Answers like the trained model: for every candidate centre x, centre y, width, height, score in the 640 x 640 picture."""

    def __init__(self, candidates):
        self.answer = np.array(candidates, dtype=np.float32).reshape(1, -1, 5).transpose(0, 2, 1)

    def run(self, _, inputs):
        assert next(iter(inputs.values())).shape == (1, 3, 640, 640), "the model gets one square picture"
        return [self.answer]


# A wide photo, 200 x 100, with a red board from 20,40 to 60,50
photo = Image.new("RGB", (200, 100), "white")
photo.paste((255, 0, 0), (20, 40, 60, 50))

# The photo is enlarged 3.2 times and gets grey bars above and below
square, scale, left, top = to_square(photo)
assert square.shape == (1, 3, 640, 640) and square.dtype == np.float32
assert (scale, left, top) == (3.2, 0, 160)
assert np.allclose(square[0, :, 160 + 144, 128], [1, 0, 0], atol=0.01), "the board is where we expect it"
assert np.allclose(square[0, :, 10, 10], 114 / 255), "grey bar"

# Boxes come back in pixels of the photo, best first. Doubtful ones are dropped, and so are second boxes around the same board
finder = BoardFinder(FakeModel([[130, 305, 128, 32, 0.50], [128, 304, 128, 32, 0.60], [510, 230, 380, 60, 0.90], [15, 210, 30, 20, 0.10]]), sure=0.3)
boards = finder.find(photo)
assert len(boards) == 2, "two boards, not three: 0.50 is the same board as 0.60, and 0.10 is not sure enough"
assert np.allclose(boards[0], [100, 12.5, 200, 31.25, 0.9], atol=0.01), "best first, cut at the edge of the photo"
assert np.allclose(boards[1], [20, 40, 60, 50, 0.6], atol=0.01), "the red board"
assert BoardFinder(FakeModel([]), sure=0.3).find(photo) == [], "no board"

# A model for larger pictures works the same way
assert to_square(photo, side=960)[0].shape == (1, 3, 960, 960) and to_square(photo, side=960)[1] == 4.8

# The cut-out has a margin, stays inside the photo and is large enough for reading
piece = cut_out(photo, boards[1])
assert piece.size[0] == 640, "small boards are enlarged"
assert piece.getpixel((piece.width // 2, piece.height // 2)) == (255, 0, 0)
assert piece.getpixel((2, 2)) == (255, 255, 255), "a little of the bus around the board"
assert cut_out(photo, (0, 0, 200, 100, 1)).size == (640, 320), "never outside the photo"

# Overlap: shared part of two boxes, 1 = same box
assert overlap((0, 0, 10, 10), (0, 0, 10, 10)) == 1
assert overlap((0, 0, 10, 10), (5, 0, 15, 10)) == 50 / 150
assert overlap((0, 0, 10, 10), (20, 20, 30, 30)) == 0

# The route number is the largest text that looks like one. Texts come from the OCR with their height in the picture.
assert route_number([Text("காஞ்சிபுரம்", 40), Text("157", 60), Text("EXP", 60), Text("21", 12)]) == "157"
assert route_number([Text("T60 தாம்பரம்", 50)]) == "T60" and route_number([Text("588b", 30)]) == "588B"
assert route_number([Text("TN 21 N 1082", 30), Text("94450 30516", 30), Text("KL.15", 30), Text("4330", 30)]) == "", "number plates and phone numbers"
assert route_number([Text("சென்னை", 40), Text("3.33", 40), Text("10:45", 40)]) == "", "times are no route numbers"
assert route_number([]) == ""
assert route_number([Text("85", 60, score=0.96)]) == "", "a doubtful number is not said"
assert route_number([Text("391", 60, score=0.8), Text("7", 10)]) == "", "and no smaller number instead of it"

# The company name on the bus also holds a town (its head office). That town is not where the bus goes. The spellings are real OCR mistakes.
for text in ("தமிழ்நாடு அரெசுப்பேருந்து விழுப்பும்", "ரசுப்பேடுந்து விழுப்பும்", "அரசு போக்துவரத்துக்கழகம் - மதுரை", "TNSTC - MADURAI", "கழகம்"):
    assert names_company(text), text
for text in ("மத்திய பேருந்து நிலையம்", "இப்பேருந்தில்", "விழுப்புரம்", "சிதம்பரம்", "விரைவுப்பேருந்து", "சொகுசுப் பேருந்து", "BUS STAND", "157", ""):
    assert not names_company(text), text
line = lambda text, left, top: Text(text, 20, (left, top, left + 100, top + 20))  # noqa: E731
kept = without_company([line("அரசு", 0, 0), line("கழகம்", 110, 2), line("கோவை", 220, 0), line("157", 330, 0), line("சென்னை", 600, 0), line("சேலம்", 110, 60)])
assert [item.text for item in kept] == ["157", "சென்னை", "சேலம்"], "numbers, texts far away and other lines stay"

# Judging what was read. Saying a wrong number or place is worse than saying nothing, so it is counted separately.
assert judge_number("157", "157") == "right" and judge_number("ML-75", "ML75") == "right"
assert judge_number("157", "") == "not found" and judge_number("157", "21") == "wrong"
assert judge_number("", "21") == "wrong" and judge_number("", "") == "nothing to read"
assert judge_places({"Chennai", "Vellore"}, {"Chennai"}) == "right", "one of the places is enough"
assert judge_places({"Chennai"}, {"Chennai", "Villupuram"}) == "wrong", "Villupuram is not on the board"
assert judge_places({"Chennai"}, set()) == "not found" and judge_places(set(), set()) == "nothing to read"

# Scoring: a box counts when it shares at least half with a marked board, and every board can be found only once
marked = [(0, 0, 10, 10), (50, 0, 60, 10)]
found = [(0, 0, 10, 9, 0.9), (0, 1, 10, 10, 0.8), (30, 0, 40, 10, 0.7), (51, 0, 61, 10, 0.6)]
assert hits(found, marked) == [True, False, False, True]
assert hits([], marked) == [] and hits(found[:1], []) == [False]

# Average precision: 1 = all boards found and nothing else, less for boxes that are no board and for missed boards
assert average_precision([(0.8, True), (0.9, True)], 2) == 1
assert average_precision([(0.9, False), (0.8, True)], 1) == 0.5
assert average_precision([(0.9, True)], 2) == 0.5
assert average_precision([], 2) == 0

# The score limit: the one that finds most boards while few photos without a board give a false alarm
photos = [([(0.9, True)], 1), ([(0.6, True), (0.4, False)], 1), ([(0.3, True)], 1), ([(0.5, False)], 0), ([], 0)]
assert best_limit(photos, false_alarms=0.0) == 0.6, "0.55 and 0.6 find the same two boards, 0.6 is stricter"
assert best_limit(photos, false_alarms=0.5) == 0.3, "one false alarm in two photos is allowed here"

# The photo list: a photographer always lands in the same part, about 6 of 10 in train
assert part_of("Anna") == part_of("Anna")
assert part_of("VtTN") == "test", "took photos of our first test set"
parts = [part_of(f"photographer {n}") for n in range(1000)]
assert 540 < parts.count("train") < 660 and 60 < parts.count("val") < 140 and 240 < parts.count("test") < 360
assert "test" not in {part_of(f"photographer {n}", india=False) for n in range(200)}, "the test is about Indian buses"

# Boxes in percent become YOLO lines: class, centre x, centre y, width, height, all from 0 to 1
assert yolo_lines("10 20 30 40") == ["0 0.200000 0.300000 0.200000 0.200000"]
assert len(yolo_lines("10 20 30 40; 50 50 60 55")) == 2 and yolo_lines("") == []

# Mistakes in the list are found
good = {"photo": "a.jpg", "part": "train", "boards": "10 20 30 40", "author": "Anna", "licence": "CC BY 4.0"}
assert problems([good]) == []
assert problems([good, {**good, "photo": "b.jpg", "part": "test"}]) == ["Anna is in train and test"]
assert problems([{**good, "boards": "30 20 10 40"}]) == ["a.jpg: wrong box 30 20 10 40"]
assert problems([good, good]) == ["a.jpg is in the list twice"]
assert problems([{**good, "licence": ""}]) == ["a.jpg: no author or licence"]

# The real list
rows = read_list()
assert problems(rows) == [], problems(rows)[:5]
print("ALL CHECKS PASSED")
