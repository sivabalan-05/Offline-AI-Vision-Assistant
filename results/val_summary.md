# Baseline results

| Model | Mode | Images | Accuracy | Abstained | Wrong | Mean latency (s) | Median latency (s) | Errors |
|---|---|---|---|---|---|---|---|---|
| val_base_smolvlm2_256m | currency | 42 | 45.2% | 0.0% | 54.8% | 2.26 | 2.24 | 0 |
| val_base_smolvlm2_256m | medicine | 50 | 4.0% | 0.0% | 96.0% | 2.76 | 2.54 | 0 |
| val_base_smolvlm2_256m | bus | 47 | 27.7% | 0.0% | 72.3% | 2.55 | 2.38 | 0 |
| val_base_smolvlm2_256m | text | 54 | 55.6% | 0.0% | 44.4% | 3.52 | 2.35 | 0 |
| val_base_smolvlm2_256m | scene | 53 | 0.0% | 0.0% | 100.0% | 2.83 | 2.71 | 0 |
| val_base_smolvlm2_256m | **ALL** | 246 | 31.5% | 0.0% | 68.5% | 2.82 | 2.49 | 0 |
| val_ft_smolvlm2_256m | currency | 42 | 71.4% | 0.0% | 28.6% | 2.28 | 2.30 | 0 |
| val_ft_smolvlm2_256m | medicine | 50 | 54.0% | 2.0% | 44.0% | 3.06 | 3.07 | 0 |
| val_ft_smolvlm2_256m | bus | 47 | 80.9% | 2.1% | 17.0% | 2.63 | 2.64 | 0 |
| val_ft_smolvlm2_256m | text | 54 | 87.0% | 0.0% | 13.0% | 2.41 | 2.25 | 0 |
| val_ft_smolvlm2_256m | scene | 53 | 0.0% | 0.0% | 100.0% | 2.57 | 2.55 | 0 |
| val_ft_smolvlm2_256m | **ALL** | 246 | 70.0% | 1.0% | 29.1% | 2.60 | 2.56 | 0 |
| val_base_smolvlm2_500m | currency | 42 | 28.6% | 0.0% | 71.4% | 3.65 | 2.54 | 0 |
| val_base_smolvlm2_500m | medicine | 50 | 24.0% | 0.0% | 76.0% | 4.33 | 4.14 | 0 |
| val_base_smolvlm2_500m | bus | 47 | 53.2% | 0.0% | 46.8% | 3.00 | 2.88 | 0 |
| val_base_smolvlm2_500m | text | 54 | 61.1% | 5.6% | 33.3% | 3.93 | 2.54 | 0 |
| val_base_smolvlm2_500m | scene | 53 | 0.0% | 0.0% | 100.0% | 3.53 | 3.33 | 0 |
| val_base_smolvlm2_500m | **ALL** | 246 | 40.4% | 1.5% | 58.1% | 3.70 | 3.22 | 0 |
| val_ft_smolvlm2_500m | currency | 42 | 71.4% | 0.0% | 28.6% | 2.48 | 2.54 | 0 |
| val_ft_smolvlm2_500m | medicine | 50 | 84.0% | 0.0% | 16.0% | 3.34 | 3.38 | 0 |
| val_ft_smolvlm2_500m | bus | 47 | 80.9% | 0.0% | 19.1% | 2.84 | 2.85 | 0 |
| val_ft_smolvlm2_500m | text | 54 | 94.4% | 0.0% | 5.6% | 2.43 | 2.40 | 0 |
| val_ft_smolvlm2_500m | scene | 53 | 20.0% | 0.0% | 80.0% | 2.80 | 2.80 | 0 |
| val_ft_smolvlm2_500m | **ALL** | 246 | 80.3% | 0.0% | 19.7% | 2.78 | 2.77 | 0 |

These are the validation photos, scored on Kaggle on 2026-12-25 (notebooks `vision-assist-256m` and `vision-assist-500m`).
`base` means before our training, `ft` means fine-tuned (after it).

- **Counted:** 203 of the 246 photos. The 256M model went from 64 to 142 right, the 500M model from 82 to 163.
- **Big against small:** on 31 photos only the trained 500M model is right, on 10 only the trained 256M model. That is very unlikely to be luck
  (p = 0.0015). Most of the gain is medicine: 42 against 27 of 50. Notes and bus boards are equal.
- **Scene:** only the 10 unclear photos are counted (right answer: "not sure"). The 256M model got none of them, the 500M model 2.
  The other 43 photos are free descriptions without keywords, so they cannot be scored this way.
- **Medicine:** visible expiry dates read right: 33 of 37 (256M) and 35 of 37 (500M). On the 13 strips without a visible date, the models
  made up a date 8 times (256M) and 6 times (500M). So the rule stays: say an expiry date only if OCR finds the same one.
- **Bus:** almost all mistakes are in the place name (for example "Gormedu" for Gorimedu).
- **Loss of the 500M run:** 0.555, 0.545 and 0.540 after rounds 1, 2 and 3 (`loss_ft_smolvlm2_500m.csv` and `.png`). The last round was the
  best one, so it was kept. The loss values of the 256M run are lost.
- **Careful:** most of these photos are drawn, in the same style as the training photos. Real photos will score lower.
  The number for the report is the 50-photo test (`finetuned_summary.md`).
