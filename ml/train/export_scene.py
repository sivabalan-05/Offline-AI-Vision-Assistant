"""Put the fine-tuned 256M model into the app, for the mode "Around me".

Usage: python ml/train/export_scene.py      (needs: pip install gguf)
It copies the two 8-bit files to app/assets/scene/ and changes one number in the picture part: the size to which each photo is
enlarged. With 2048 the model looks at up to 17 pieces of the photo, with 512 at 2. That is 6 times faster, and on 42 photos of streets and
rooms it named just as many things (see results/finetuned_summary.md).
"""

import shutil
from pathlib import Path

from gguf import GGUFReader

ROOT = Path(__file__).resolve().parents[2]
SIZE = 512


def main():
    source, app = ROOT / "models/ft_smolvlm2_256m/gguf", ROOT / "app/assets/scene"
    shutil.copy(source / "text-q8_0.gguf", app / "words-1.gguf")
    picture = app / "picture-1.gguf"
    shutil.copy(source / "mmproj-q8_0.gguf", picture)
    reader = GGUFReader(picture, "r+")
    field = reader.get_field("clip.vision.preproc_image_size")
    field.parts[field.data[0]][0] = SIZE
    reader.data.flush()
    for file in (app / "words-1.gguf", picture):
        print(f"{file.name}: {file.stat().st_size / 1e6:.0f} MB")


if __name__ == "__main__":
    main()
