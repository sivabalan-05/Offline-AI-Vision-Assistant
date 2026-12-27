# Vision Assist

**Offline AI Vision Assistant for Visually Impaired People Using a Fine-Tuned Vision-Language Model**
B.Tech IT final-year project, Manakula Vinayagar Institute of Technology (2026–27)

An app (Android, iPhone, Windows) that helps blind and low-vision users in India:

| Mode | What it does |
|---|---|
| Currency | Identifies Indian rupee notes, counts totals |
| Bus | Reads the bus route number and destination |
| Medicine | Reads medicine name, strength and expiry date |
| Text | Reads Tamil and English signboards and documents |
| Scene | Describes what is in front of the user |
| Obstacle & hazard alert | Warns about obstacles with distance while walking |
| Medicine reminder | Reminds on schedule and verifies the scanned strip |

Everything runs **offline on the device**. The screen is in English; answers are spoken in **Tamil, English, Malayalam or Hindi**.

## How it works (two-stage pipeline)

```
Live camera ─► tiny detector + quality check ─► beep/vibration guidance ─► auto-capture
            ─► mode router ─► fast classifier / fine-tuned VLM ─► confidence check ─► spoken answer
```

The VLM is a compact model (SmolVLM2 family) fine-tuned with **QLoRA** on an Indian-context dataset,
then quantized to 8-bit for phones. Base paper: *Small yet Assistive: Spatially-Aware Post-Training
for Low Vision* (arXiv:2609.28757, 2026).

## Project layout

```
vision assist/
├── README.md                 ← this file
├── docs/
│   ├── PLAN.md               ← phases, tasks, who does what
│   ├── SETUP_MAC.md          ← install steps for your Mac
│   └── DATA_COLLECTION_GUIDE.md
├── ml/
│   ├── requirements.txt      ← Python packages (Transformers backend)
│   ├── requirements-mlx.txt  ← optional, faster on Apple Silicon
│   ├── baseline/             ← test the base model before fine-tuning
│   │   ├── make_labels.py    ← converts iPhone photos, builds labels.csv
│   │   ├── run_baseline.py   ← runs a model on the test set
│   │   ├── score.py          ← accuracy / latency table
│   │   ├── prompts.py        ← the prompt for each mode
│   │   └── backends.py       ← transformers / mlx / dummy model runners
│   └── tests/test_pipeline.py
├── data/test_set/            ← your test photos + labels.csv
├── results/                  ← model answers and score tables
└── app/                      ← Flutter app (Phase 4)
```

## Current phase: 1 — Setup and baseline

1. Follow **docs/SETUP_MAC.md** to install Python packages.
2. Run the self-test: `python ml/tests/test_pipeline.py` → should print `ALL CHECKS PASSED`.
3. Take 20–30 test photos (see **docs/DATA_COLLECTION_GUIDE.md**, "Phase 1 test set").
4. Run the base model and score it (commands in SETUP_MAC.md, step 5).
5. Send the score table back so we can see where the base model fails on Indian objects.

## Test devices

| Device | Tier |
|---|---|
| iPhone 17 Pro | High-end (main demo phone) |
| iPhone 12 | Older iPhone (4 GB RAM) |
| Samsung Galaxy M31 | Budget Android (toughest test) |
