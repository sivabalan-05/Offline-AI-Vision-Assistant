"""Train a small, fast rupee-note classifier (MobileNetV3-Small, about 1.5 million weights).

Why: the VLMs read only 25-50 % of the notes, and the app needs an instant answer on weak phones.
Data: our two public note sets (old and new designs) + VizWiz photos without money.
How: start from a network trained on ImageNet and teach it 8 classes: 7 note values + "none" (no note).
Safety: if the best class is "none" or its probability is below SURE, the answer is "not sure".

Usage: python ml/train/currency_classifier.py    (about 1-2 minutes on the Mac)
Output: models/currency_mobilenet.pt and results/currency_classifier.csv (test photos, same format as the VLMs)
"""

import csv
import random
import re
import sys
import time
from collections import defaultdict
from pathlib import Path

import torch
from PIL import Image, ImageOps
from torch import nn
from torchvision import models
from torchvision.transforms import v2

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "baseline"))
from run_baseline import OUT_FIELDS  # noqa: E402

CLASSES = ["10", "20", "50", "100", "200", "500", "2000", "none"]
SURE = 0.8        # chosen before looking at the test photos
EPOCHS, BATCH = 25, 32
MONEY = re.compile(r"money|dollar|bill|currency|cash|bank ?note|rupee|coin", re.I)  # never use these as "none"
NORMAL = [v2.ToImage(), v2.ToDtype(torch.float32, scale=True),
          v2.Normalize([0.485, 0.456, 0.406], [0.229, 0.224, 0.225])]
# Real use: any direction, half in the frame, dark, blurry.
TRAIN_VIEW = v2.Compose([v2.RandomRotation(180), v2.RandomResizedCrop(224, scale=(0.35, 1.0)), v2.RandomPerspective(0.3),
                         v2.ColorJitter(0.5, 0.4, 0.3, 0.03), v2.RandomApply([v2.GaussianBlur(9, (0.5, 3.0))], 0.3), *NORMAL])
TEST_VIEW = v2.Compose([v2.Resize((224, 224)), *NORMAL])


def load(path):
    with Image.open(path) as im:
        return ImageOps.exif_transpose(im).convert("RGB").resize((320, 320))


def read_split(name):
    """(photo, class number) for all note photos, and scene photos without money as 'none'."""
    data = []
    with open(ROOT / "data" / "public" / "labels_currency_old_new.csv", newline="", encoding="utf-8") as f:
        by_value = defaultdict(list)
        for r in csv.DictReader(f):
            by_value[r["expected_answer"].split()[0]].append(ROOT / "data" / "public" / r["image_path"])
    for label, paths in by_value.items():  # sorted by time, so the last 15 % are other moments than the rest
        cut = int(len(paths) * 0.85)
        data += [(load(p), CLASSES.index(label)) for p in (paths[:cut] if name == "train" else paths[cut:])]
    with open(ROOT / "data" / "splits" / f"{name}.csv", newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            if r["source"] == "notes":
                label = r["expected_answer"].split()[0]
            elif r["source"] == "vizwiz" and not MONEY.search(r["expected_answer"]):
                label = "none"
            else:
                continue
            data.append((load(ROOT / "data" / r["image_path"]), CLASSES.index(label)))
    return data


def predict(model, image, device):
    with torch.no_grad():
        p = model(TEST_VIEW(image)[None].to(device)).softmax(1)[0].cpu()
    best = int(p.argmax())
    sure = p[best] >= SURE and CLASSES[best] != "none"
    return best, f"{CLASSES[best]} rupees" if sure else "not sure", float(p[best])


def main():
    random.seed(0)
    torch.manual_seed(0)
    device = "cuda" if torch.cuda.is_available() else "mps" if torch.backends.mps.is_available() else "cpu"
    train, val = read_split("train"), read_split("val")
    model = models.mobilenet_v3_small(weights="IMAGENET1K_V1")
    model.classifier[3] = nn.Linear(1024, len(CLASSES))
    model.to(device)

    steps = EPOCHS * (len(train) // BATCH)
    optimizer = torch.optim.AdamW(model.parameters(), lr=1e-3, weight_decay=0.05)
    schedule = torch.optim.lr_scheduler.OneCycleLR(optimizer, 1e-3, total_steps=steps)
    counts = torch.bincount(torch.tensor([y for _, y in train]), minlength=len(CLASSES)).float()
    loss_fn = nn.CrossEntropyLoss(weight=(counts.mean() / counts).to(device), label_smoothing=0.05)
    print(f"{len(train)} training photos, {len(val)} validation photos, {device}")
    for epoch in range(EPOCHS):
        model.train()
        random.shuffle(train)
        total = 0.0
        for i in range(0, len(train) - BATCH + 1, BATCH):
            images, labels = zip(*train[i:i + BATCH])
            loss = loss_fn(model(torch.stack([TRAIN_VIEW(im) for im in images]).to(device)), torch.tensor(labels).to(device))
            optimizer.zero_grad()
            loss.backward()
            optimizer.step()
            schedule.step()
            total += loss.item()
        if epoch % 5 == 4:
            print(f"round {epoch + 1}: loss {total / (len(train) // BATCH):.3f}", flush=True)

    model.eval()
    (ROOT / "models").mkdir(exist_ok=True)
    torch.save({"weights": model.state_dict(), "classes": CLASSES}, ROOT / "models" / "currency_mobilenet.pt")
    results = [(CLASSES[y], predict(model, im, device)[1]) for im, y in val]
    notes = [(y, a) for y, a in results if y != "none"]
    others = [a for y, a in results if y == "none"]
    print(f"validation notes: {sum(a == y + ' rupees' for y, a in notes)} right, "
          f"{sum(a == 'not sure' for _, a in notes)} not sure, of {len(notes)}")
    print(f"validation photos without a note: {sum(a != 'not sure' for a in others)} false alarms of {len(others)}")

    model.to("cpu")  # time it on the CPU, like a phone without GPU support
    with open(ROOT / "data" / "test_set" / "labels.csv", newline="", encoding="utf-8") as f:
        rows = [r for r in csv.DictReader(f) if r["mode"] == "currency"]
    with open(ROOT / "results" / "currency_classifier.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=OUT_FIELDS)
        w.writeheader()
        for r in rows:
            start = time.perf_counter()
            best, answer, p = predict(model, load(ROOT / "data" / "test_set" / r["image_path"]), "cpu")
            w.writerow({**{k: r.get(k, "") for k in OUT_FIELDS}, "answer": answer, "model": "currency_mobilenet",
                        "backend": "torch", "machine": "Mac CPU", "latency_s": f"{time.perf_counter() - start:.3f}"})
            print(f"{Path(r['image_path']).name:20s} {answer:12s} (best guess {CLASSES[best]}, {p:.2f})")


if __name__ == "__main__":
    main()
