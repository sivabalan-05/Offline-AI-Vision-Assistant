"""Find the route boards of a bus in a photo and cut them out, so that they can be read.

The model is a YOLO26n, trained on Kaggle with ml/train/kaggle_boards.ipynb. It gets the whole photo as one square
picture and answers with thousands of candidate boxes, each with a score from 0 to 1. Boxes with a low score are dropped:
saying nothing is better than reading an advert as the route. Of several boxes around the same board only the best stays.

Usage: python ml/detect/find_board.py photo.jpg    ->  prints the boxes and saves the cut-outs next to the photo
"""

import sys
from pathlib import Path

import numpy as np
import onnxruntime
from PIL import Image, ImageOps

MODEL = Path(__file__).resolve().parents[2] / "models" / "bus_board_yolo26n.onnx"
SIDE = 640      # the model sees a square picture of this size
SURE = 0.45     # lowest score that counts as a board (chosen on the validation photos by eval_boards.py)
SAME = 0.5      # boxes that overlap this much are around the same board
MARGIN = 0.25   # a little of the bus around the board, in board heights
READABLE = 640  # small cut-outs are enlarged until their long side has this many pixels (480, 960 and 1280 read worse)


def to_square(photo, side=SIDE):
    """Shrink the photo to fit the square and fill the rest with grey. Also returns what is needed to go back."""
    scale = min(side / photo.width, side / photo.height)
    small = photo.resize((round(photo.width * scale), round(photo.height * scale)), Image.BILINEAR)
    left, top = (side - small.width) // 2, (side - small.height) // 2
    square = Image.new("RGB", (side, side), (114, 114, 114))
    square.paste(small, (left, top))
    values = np.asarray(square, dtype=np.float32) / 255
    return values.transpose(2, 0, 1)[None], scale, left, top  # colour first, as the model wants it


class BoardFinder:
    def __init__(self, model=MODEL, sure=SURE, side=SIDE):
        if isinstance(model, (str, Path)):
            model = onnxruntime.InferenceSession(str(model), providers=["CPUExecutionProvider"])
        self.model, self.sure, self.side = model, sure, side

    def find(self, photo):
        """Boards as (left, top, right, bottom, score) in pixels of the photo, best first."""
        square, scale, left, top = to_square(photo, self.side)
        answer = self.model.run(None, {"images": square})[0][0]  # one column per candidate: centre x, centre y, width, height, score
        boards = []
        for x, y, w, h, score in sorted(answer[:, answer[4] >= self.sure].T.tolist(), key=lambda box: -box[4]):
            board = (max(0, (x - w / 2 - left) / scale), max(0, (y - h / 2 - top) / scale),
                     min(photo.width, (x + w / 2 - left) / scale), min(photo.height, (y + h / 2 - top) / scale), score)
            if all(overlap(board, better) < SAME for better in boards):
                boards.append(board)
        return boards


def cut_out(photo, board):
    left, top, right, bottom = board[:4]
    margin = MARGIN * (bottom - top)
    piece = photo.crop((round(max(0, left - margin)), round(max(0, top - margin)),
                        round(min(photo.width, right + margin)), round(min(photo.height, bottom + margin))))
    larger = READABLE / max(piece.size)
    if larger > 1:
        piece = piece.resize((round(piece.width * larger), round(piece.height * larger)), Image.BICUBIC)
    return piece


def overlap(a, b):
    """Shared area of two boxes divided by the area they cover together (0 = apart, 1 = the same box)."""
    width = min(a[2], b[2]) - max(a[0], b[0])
    height = min(a[3], b[3]) - max(a[1], b[1])
    if width <= 0 or height <= 0:
        return 0.0
    shared = width * height
    return shared / ((a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - shared)


def main():
    finder = BoardFinder()
    for path in map(Path, sys.argv[1:]):
        photo = ImageOps.exif_transpose(Image.open(path)).convert("RGB")
        for number, board in enumerate(finder.find(photo), 1):
            print(path.name, "board", number, [round(v) for v in board[:4]], f"score {board[4]:.2f}")
            cut_out(photo, board).save(path.with_name(f"{path.stem}_board{number}.jpg"), quality=95)


if __name__ == "__main__":
    main()
