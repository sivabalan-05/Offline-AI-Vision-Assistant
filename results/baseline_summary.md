# Baseline results

| Model | Mode | Images | Accuracy | Abstained | Wrong | Mean latency (s) | Median latency (s) | Errors |
|---|---|---|---|---|---|---|---|---|
| base_paper_smolvlblv | currency | 12 | 50.0% | 0.0% | 50.0% | 1.72 | 1.67 | 0 |
| base_paper_smolvlblv | medicine | 15 | 6.7% | 80.0% | 13.3% | 2.15 | 2.05 | 0 |
| base_paper_smolvlblv | bus | 7 | 0.0% | 0.0% | 100.0% | 2.20 | 2.19 | 0 |
| base_paper_smolvlblv | text | 9 | 22.2% | 11.1% | 66.7% | 2.81 | 2.76 | 0 |
| base_paper_smolvlblv | scene | 7 | 42.9% | 0.0% | 57.1% | 2.75 | 2.79 | 0 |
| base_paper_smolvlblv | **ALL** | 50 | 24.0% | 26.0% | 50.0% | 2.26 | 2.13 | 0 |
| base_smolvlm2_256m | currency | 12 | 50.0% | 0.0% | 50.0% | 1.38 | 1.25 | 0 |
| base_smolvlm2_256m | medicine | 15 | 20.0% | 0.0% | 80.0% | 1.82 | 1.63 | 0 |
| base_smolvlm2_256m | bus | 7 | 14.3% | 0.0% | 85.7% | 1.63 | 1.64 | 0 |
| base_smolvlm2_256m | text | 9 | 0.0% | 0.0% | 100.0% | 1.95 | 1.68 | 0 |
| base_smolvlm2_256m | scene | 7 | 28.6% | 0.0% | 71.4% | 1.77 | 1.77 | 0 |
| base_smolvlm2_256m | **ALL** | 50 | 24.0% | 0.0% | 76.0% | 1.70 | 1.65 | 0 |
| base_smolvlm2_500m | currency | 12 | 25.0% | 0.0% | 75.0% | 2.40 | 2.17 | 0 |
| base_smolvlm2_500m | medicine | 15 | 20.0% | 0.0% | 80.0% | 2.58 | 2.29 | 0 |
| base_smolvlm2_500m | bus | 7 | 0.0% | 0.0% | 100.0% | 2.15 | 2.19 | 0 |
| base_smolvlm2_500m | text | 9 | 22.2% | 55.6% | 22.2% | 2.16 | 1.91 | 0 |
| base_smolvlm2_500m | scene | 7 | 14.3% | 0.0% | 85.7% | 2.49 | 2.30 | 0 |
| base_smolvlm2_500m | **ALL** | 50 | 18.0% | 10.0% | 72.0% | 2.39 | 2.24 | 0 |
