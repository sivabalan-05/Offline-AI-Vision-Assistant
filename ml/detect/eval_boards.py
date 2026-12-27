"""Fair test of the bus board detector on photos of people whose photos it has never seen (part "test" in data/bus_boards.csv).

1. The score limit is chosen on the validation photos, never on the test photos.
2. On the test photos we count: boards found, wrong boxes, and photos without a board that still gave a box.

Only uses the finished model, no training: about a minute on the Mac.
Usage: python ml/detect/eval_boards.py [model.onnx] [side of the picture, 640 or 960]
"""

import csv
import sys
from pathlib import Path

from PIL import Image

sys.path.append(str(Path(__file__).resolve().parents[1] / "data"))
from bus_boards import PHOTOS, ROOT, boxes, read_list  # noqa: E402
from find_board import MODEL, SIDE, BoardFinder, overlap  # noqa: E402

SAME = 0.5          # a found box is right when it shares at least half with a marked board (the usual rule, "mAP50")
FALSE_ALARMS = 0.1  # at most 1 of 10 photos without a board may give a box


def hits(found, marked):
    """For each found box, best first: is it a marked board that was not found before?"""
    left, result = list(marked), []
    for box in found:
        best = max(left, key=lambda board: overlap(box, board), default=None)
        right = best is not None and overlap(box, best) >= SAME
        if right:
            left.remove(best)
        result.append(right)
    return result


def average_precision(scored, boards):
    """One number over all score limits. 1 = every board found and nothing else. scored = (score, right?) of all boxes."""
    right, precision = 0, []
    for number, (_, hit) in enumerate(sorted(scored, key=lambda box: -box[0]), 1):
        if hit:
            right += 1
            precision.append(right / number)
    return sum(max(precision[i:]) for i in range(len(precision))) / boards


def best_limit(photos, false_alarms=FALSE_ALARMS):
    """The score limit that finds the most boards without too many false alarms; if several do, the strictest of them.
    photos = (boxes as (score, right?), number of marked boards)."""
    most, best = -1, 0.95
    without = [scored for scored, boards in photos if boards == 0]
    for limit in [n / 20 for n in range(1, 20)]:  # 0.05, 0.10 ... 0.95
        alarms = sum(any(score >= limit for score, _ in scored) for scored in without)
        found = sum(right and score >= limit for scored, _ in photos for score, right in scored)
        if alarms <= false_alarms * len(without) and found >= most:
            most, best = found, limit
    return best


def look(finder, row):
    """Run the model on one photo and compare with the marked boards."""
    photo = Image.open(PHOTOS / row["photo"]).convert("RGB")
    marked = [(l * photo.width / 100, t * photo.height / 100, r * photo.width / 100, b * photo.height / 100)
              for l, t, r, b in boxes(row["boards"])]
    found = finder.find(photo)
    return [(box[4], right) for box, right in zip(found, hits(found, marked))], len(marked)


def summary(photos, limit):
    with_board = [scored for scored, boards in photos if boards]
    without = [scored for scored, boards in photos if not boards]
    sure = [[right for score, right in scored if score >= limit] for scored in with_board]
    boards, all_boxes = sum(boards for _, boards in photos), [box for scored, _ in photos for box in scored]
    alarms = sum(any(score >= limit for score, _ in scored) for scored in without)
    wrong = sum(score >= limit and not right for score, right in all_boxes)
    return [f"photos with a board: {sum(any(rights) for rights in sure)} of {len(with_board)} found, "
            f"in {sum(rights[:1] == [True] for rights in sure)} the best box is a board",
            f"photos without a board: {alarms} of {len(without)} gave a false alarm",
            f"boards: {sum(map(sum, sure))} of {boards} found, {wrong} wrong boxes, mAP50 {average_precision(all_boxes, boards):.3f}"]


def main():
    model = Path(sys.argv[1]) if len(sys.argv) > 1 else MODEL
    side = int(sys.argv[2]) if len(sys.argv) > 2 else SIDE
    finder = BoardFinder(model, sure=0.05, side=side)  # keep doubtful boxes too, the limit comes afterwards
    rows = {part: [row for row in read_list() if row["part"] == part] for part in ("val", "test")}
    photos = {part: [look(finder, row) for row in rows[part]] for part in rows}
    limit = best_limit(photos["val"])
    print(f"{model.name}, {side} px, score limit {limit} (chosen on the validation photos)")
    for part in photos:
        print(f"\n{part}:", *summary(photos[part], limit), sep="\n  ")
    with open(ROOT / "results" / "bus_boards.csv", "w", newline="", encoding="utf-8") as f:
        table = csv.writer(f)
        table.writerow(["photo", "boards", "found", "wrong_boxes", "best_score"])
        for row, (scored, boards) in zip(rows["test"], photos["test"]):
            rights = [right for score, right in scored if score >= limit]
            table.writerow([row["photo"], boards, sum(rights), len(rights) - sum(rights), f"{scored[0][0]:.2f}" if scored else ""])


if __name__ == "__main__":
    main()
