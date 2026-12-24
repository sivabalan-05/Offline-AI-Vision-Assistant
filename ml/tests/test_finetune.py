"""Check the training batches: the model must learn the answer only, not the question or the padding.

Usage: python ml/tests/test_finetune.py    (needs data/kaggle/pack from ml/train/pack_kaggle.py)
"""

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "train"))
from finetune import IGNORE, Collator, read_rows  # noqa: E402
from transformers import AutoProcessor  # noqa: E402

PACK = ROOT / "data" / "kaggle" / "pack"


def main():
    processor = AutoProcessor.from_pretrained("HuggingFaceTB/SmolVLM2-256M-Video-Instruct")
    rows = read_rows(PACK / "train.csv")
    picked = [next(r for r in rows if r["mode"] == m) for m in ("currency", "medicine", "bus", "text", "scene")]
    batch = Collator(processor, PACK, turn_medicine=1.0)(picked)
    for row, labels in zip(picked, batch["labels"]):
        learned = processor.tokenizer.decode(labels[labels != IGNORE])
        assert learned == f" {row['expected_answer']}<end_of_utterance>\n", (row["mode"], learned)
        print(f"ok {row['mode']:8s} learns: {learned.strip()}")

    train, val = ({r["image_path"] for r in read_rows(PACK / f"{n}.csv")} for n in ("train", "val"))
    assert not train & val, "a photo is in both train and val"
    assert not any("test" in p or "own_" in p for p in train | val), "a test photo is in the upload"
    print("ALL CHECKS PASSED")


if __name__ == "__main__":
    main()
