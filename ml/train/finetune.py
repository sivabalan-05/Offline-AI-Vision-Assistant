"""Fine-tune SmolVLM2 on our Indian data with QLoRA.

What QLoRA means:
  - the big model is loaded in 4-bit numbers (small memory) and FROZEN,
  - small extra matrices (LoRA, rank 16) are added to its layers, and only these are trained,
  - at the end the LoRA matrices are merged into the model, which gives one normal model again.

Kaggle (NVIDIA GPU):  python finetune.py --data <folder with train.csv> --out /kaggle/working/ft256
Mac (small check):    python ml/train/finetune.py --data data/kaggle/pack --out /tmp/ft --limit 8 --epochs 1
4-bit needs an NVIDIA GPU. On a Mac the same code runs as plain LoRA (no 4-bit).

Output: <out>/adapter (LoRA only, a few MB) and <out>/merged (full model, used by run_baseline.py).
"""

import argparse
import csv
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "baseline")]  # prompts.py: Kaggle upload / project folder

import torch  # noqa: E402
from PIL import Image, ImageOps  # noqa: E402
from prompts import prompt_for  # noqa: E402

IGNORE = -100  # the loss skips every token with this label
# Attention and feed-forward layers. The names match the language model, and q/k/v of the vision model.
LORA_LAYERS = ["q_proj", "k_proj", "v_proj", "o_proj", "gate_proj", "up_proj", "down_proj"]


def read_rows(path, limit=0):
    with open(path, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    random.Random(0).shuffle(rows)
    return rows[:limit] if limit else rows


class Collator:
    """Turns a few rows (photo, question, answer) into one training batch."""

    def __init__(self, processor, root, turn_medicine=0.0):
        self.processor, self.root, self.turn_medicine = processor, Path(root), turn_medicine

    def load(self, row):
        with Image.open(self.root / row["image_path"]) as im:
            im = ImageOps.exif_transpose(im).convert("RGB")
        # A blind user cannot know which way up a strip is, so some strips are turned.
        if row["mode"] == "medicine" and random.random() < self.turn_medicine:
            im = im.rotate(random.choice([90, 180, 270]), expand=True)
        return im

    def __call__(self, rows):
        texts, answers = [], []
        for r in rows:
            user = {"role": "user", "content": [{"type": "image"},
                                                {"type": "text", "text": prompt_for(r["mode"], r["question"])}]}
            reply = {"role": "assistant", "content": [{"type": "text", "text": r["expected_answer"]}]}
            prompt = self.processor.apply_chat_template([user], add_generation_prompt=True)
            full = self.processor.apply_chat_template([user, reply])
            texts.append(full)
            answers.append(full[len(prompt):])  # " 500 rupees<end_of_utterance>\n"
        batch = self.processor(text=texts, images=[[self.load(r)] for r in rows], padding=True,
                               padding_side="right", return_tensors="pt")
        # Learn only the answer: every token of the photo, the question and the padding is ignored.
        labels = torch.full_like(batch["input_ids"], IGNORE)
        for i, answer in enumerate(answers):
            end = int(batch["attention_mask"][i].sum())
            start = end - len(self.processor.tokenizer(answer, add_special_tokens=False)["input_ids"])
            labels[i, start:end] = batch["input_ids"][i, start:end]
        batch["labels"] = labels
        return batch


def load_for_training(model_id, on_gpu):
    from peft import LoraConfig, get_peft_model, prepare_model_for_kbit_training
    from transformers import AutoModelForImageTextToText, BitsAndBytesConfig

    if on_gpu:
        four_bit = BitsAndBytesConfig(load_in_4bit=True, bnb_4bit_quant_type="nf4", bnb_4bit_use_double_quant=True,
                                      bnb_4bit_compute_dtype=torch.float16)
        model = AutoModelForImageTextToText.from_pretrained(model_id, quantization_config=four_bit,
                                                            dtype=torch.float16, device_map={"": 0})
        model = prepare_model_for_kbit_training(model, gradient_checkpointing_kwargs={"use_reentrant": False})
    else:
        model = AutoModelForImageTextToText.from_pretrained(model_id, dtype=torch.float32)
        model.enable_input_require_grads()
    model.config.use_cache = False
    model = get_peft_model(model, LoraConfig(r=16, lora_alpha=32, lora_dropout=0.05, target_modules=LORA_LAYERS))
    model.print_trainable_parameters()
    return model


def merge(model_id, adapter, out):
    """Add the LoRA matrices to a fresh, full-precision copy of the model and save it as one model."""
    from peft import PeftModel
    from transformers import AutoModelForImageTextToText
    base = AutoModelForImageTextToText.from_pretrained(model_id, dtype=torch.float32)
    PeftModel.from_pretrained(base, adapter).merge_and_unload().to(torch.float16).save_pretrained(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--data", required=True, type=Path, help="Folder with train.csv, val.csv and the images")
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--model", default="HuggingFaceTB/SmolVLM2-256M-Video-Instruct")
    ap.add_argument("--epochs", type=float, default=3)
    ap.add_argument("--batch", type=int, default=2, help="Photos per step")
    ap.add_argument("--accumulate", type=int, default=4, help="Steps added up before one update")
    ap.add_argument("--lr", type=float, default=1e-4)
    ap.add_argument("--limit", type=int, default=0, help="Use only N rows (quick check)")
    args = ap.parse_args()

    from transformers import AutoProcessor, Trainer, TrainingArguments, set_seed
    set_seed(0)
    on_gpu = torch.cuda.is_available()
    processor = AutoProcessor.from_pretrained(args.model)
    train, val = (read_rows(args.data / f"{name}.csv", args.limit) for name in ("train", "val"))
    print(f"{len(train)} training rows, {len(val)} validation rows, 4-bit: {on_gpu}")

    class VisionTrainer(Trainer):
        """Same as Trainer, but validation photos are never turned."""

        def get_eval_dataloader(self, eval_dataset=None):
            keep, self.data_collator = self.data_collator, Collator(processor, args.data)
            loader = super().get_eval_dataloader(eval_dataset)
            self.data_collator = keep
            return loader

    updates = max(1, int(len(train) * args.epochs / args.batch / args.accumulate))
    trainer = VisionTrainer(
        model=load_for_training(args.model, on_gpu),
        args=TrainingArguments(
            output_dir=str(args.out / "checkpoints"), num_train_epochs=args.epochs, learning_rate=args.lr,
            per_device_train_batch_size=args.batch, per_device_eval_batch_size=args.batch,
            gradient_accumulation_steps=args.accumulate, warmup_steps=max(1, updates // 20),
            lr_scheduler_type="cosine", fp16=on_gpu, gradient_checkpointing=True,
            gradient_checkpointing_kwargs={"use_reentrant": False}, eval_strategy="epoch", save_strategy="epoch",
            save_total_limit=1, load_best_model_at_end=True, metric_for_best_model="eval_loss",
            logging_steps=10, report_to="none", remove_unused_columns=False, label_names=["labels"],
            dataloader_num_workers=2 if on_gpu else 0, seed=0),
        train_dataset=train, eval_dataset=val, data_collator=Collator(processor, args.data, turn_medicine=0.5))
    trainer.train()

    trainer.model.save_pretrained(args.out / "adapter")
    merge(args.model, args.out / "adapter", args.out / "merged")
    processor.save_pretrained(args.out / "merged")
    print(f"Saved {args.out / 'adapter'} and {args.out / 'merged'}")


if __name__ == "__main__":
    main()
