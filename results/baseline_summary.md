# Baseline results

| Model | Mode | Images | Accuracy | Abstained | Wrong | Mean latency (s) | Median latency (s) | Errors |
|---|---|---|---|---|---|---|---|---|
| base_paper_smolvlblv | currency | 9 | 55.6% | 0.0% | 44.4% | 1.73 | 1.94 | 0 |
| base_paper_smolvlblv | medicine | 5 | 60.0% | 0.0% | 40.0% | 2.55 | 2.42 | 0 |
| base_paper_smolvlblv | bus | 5 | 0.0% | 0.0% | 100.0% | 2.14 | 2.11 | 0 |
| base_paper_smolvlblv | text | 6 | 33.3% | 16.7% | 50.0% | 2.69 | 2.62 | 0 |
| base_paper_smolvlblv | scene | 5 | 40.0% | 0.0% | 60.0% | 2.71 | 2.75 | 0 |
| base_paper_smolvlblv | **ALL** | 30 | 40.0% | 3.3% | 56.7% | 2.29 | 2.22 | 0 |
| base_smolvlm2_256m | currency | 9 | 55.6% | 0.0% | 44.4% | 1.48 | 1.63 | 0 |
| base_smolvlm2_256m | medicine | 5 | 60.0% | 0.0% | 40.0% | 2.01 | 2.08 | 0 |
| base_smolvlm2_256m | bus | 5 | 20.0% | 0.0% | 80.0% | 1.63 | 1.63 | 0 |
| base_smolvlm2_256m | text | 6 | 0.0% | 0.0% | 100.0% | 2.10 | 1.99 | 0 |
| base_smolvlm2_256m | scene | 5 | 20.0% | 0.0% | 80.0% | 1.73 | 1.73 | 0 |
| base_smolvlm2_256m | **ALL** | 30 | 33.3% | 0.0% | 66.7% | 1.76 | 1.66 | 0 |
| base_smolvlm2_500m | currency | 9 | 22.2% | 0.0% | 77.8% | 2.62 | 2.98 | 0 |
| base_smolvlm2_500m | medicine | 5 | 60.0% | 0.0% | 40.0% | 2.52 | 2.32 | 0 |
| base_smolvlm2_500m | bus | 5 | 0.0% | 0.0% | 100.0% | 2.17 | 2.18 | 0 |
| base_smolvlm2_500m | text | 6 | 33.3% | 50.0% | 16.7% | 2.29 | 2.19 | 0 |
| base_smolvlm2_500m | scene | 5 | 20.0% | 0.0% | 80.0% | 2.53 | 2.28 | 0 |
| base_smolvlm2_500m | **ALL** | 30 | 26.7% | 10.0% | 63.3% | 2.45 | 2.27 | 0 |

## Notes (2026-12-19)
- **Test set:** 30 photos from Wikimedia Commons (open licences, list in `data/test_set/sources.csv`):
  currency 9, medicine 5, bus 5, text 6, scene 5. Not shot by us on the iPhone, so they are cleaner than a
  blind user's photos; 4 currency images are official RBI scans. Add own iPhone photos later for the final report.
- **Run:** MacBook Air M4, PyTorch on MPS, float32, greedy decoding, max 96 new tokens. Latency excludes model loading.
- **Scoring:** keywords per photo (see `labels.csv`); numbers must match whole numbers. Bus needs route **and**
  destination. "Abstained" includes "no text" answers even when text was present.

## What the answers show
- **SmolVLM2-500M** gets stuck repeating digits on 5 of 9 notes ("1000000000…"); same output on CPU, so it is the
  model, not a bug. Reads no bus route number correctly (reads the fleet number, e.g. "CDI 2388", instead).
- **SmolVLM2-256M** is better than 500M on currency and reads short codes ("21G", "34-A"), but answers Tamil
  text with Telugu-looking gibberish.
- **Base paper (Smol-VL-BLV)** answers currency well but guesses "500 rupees" when unsure; in text mode it describes
  the scene ("a green sign ... 1 kilometer ahead") instead of reading the words; scene answers always say
  "approximately 1 meter ahead".
- **Medicine:** two models answer "650 mg" for strips that are not 650 mg. 650 mg is the example in the medicine
  prompt, so the prompt is leaking into answers. Fix the prompt before Phase 3, keeping the same prompt for
  base vs fine-tuned.
- **No model reads Tamil reliably** and none reads bus route boards: this confirms the Phase 2 dataset focus
  (Tamil text, bus boards, rupee notes, medicine strips).
