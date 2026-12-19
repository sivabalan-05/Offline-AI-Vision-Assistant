# Baseline results

| Model | Mode | Images | Accuracy | Abstained | Wrong | Mean latency (s) | Median latency (s) | Errors |
|---|---|---|---|---|---|---|---|---|
| base_paper_smolvlblv | currency | 9 | 55.6% | 0.0% | 44.4% | 1.74 | 1.95 | 0 |
| base_paper_smolvlblv | medicine | 5 | 20.0% | 40.0% | 40.0% | 2.38 | 2.35 | 0 |
| base_paper_smolvlblv | bus | 5 | 0.0% | 0.0% | 100.0% | 2.18 | 2.17 | 0 |
| base_paper_smolvlblv | text | 6 | 33.3% | 16.7% | 50.0% | 2.73 | 2.67 | 0 |
| base_paper_smolvlblv | scene | 5 | 40.0% | 0.0% | 60.0% | 2.78 | 2.81 | 0 |
| base_paper_smolvlblv | **ALL** | 30 | 33.3% | 10.0% | 56.7% | 2.29 | 2.18 | 0 |
| base_smolvlm2_256m | currency | 9 | 55.6% | 0.0% | 44.4% | 1.46 | 1.65 | 0 |
| base_smolvlm2_256m | medicine | 5 | 60.0% | 0.0% | 40.0% | 2.07 | 1.93 | 0 |
| base_smolvlm2_256m | bus | 5 | 20.0% | 0.0% | 80.0% | 1.64 | 1.64 | 0 |
| base_smolvlm2_256m | text | 6 | 0.0% | 0.0% | 100.0% | 2.11 | 2.01 | 0 |
| base_smolvlm2_256m | scene | 5 | 20.0% | 0.0% | 80.0% | 1.75 | 1.77 | 0 |
| base_smolvlm2_256m | **ALL** | 30 | 33.3% | 0.0% | 66.7% | 1.77 | 1.67 | 0 |
| base_smolvlm2_500m | currency | 9 | 22.2% | 0.0% | 77.8% | 2.71 | 3.00 | 0 |
| base_smolvlm2_500m | medicine | 5 | 40.0% | 0.0% | 60.0% | 2.86 | 2.29 | 0 |
| base_smolvlm2_500m | bus | 5 | 0.0% | 0.0% | 100.0% | 2.19 | 2.20 | 0 |
| base_smolvlm2_500m | text | 6 | 33.3% | 50.0% | 16.7% | 2.28 | 2.16 | 0 |
| base_smolvlm2_500m | scene | 5 | 20.0% | 0.0% | 80.0% | 2.54 | 2.30 | 0 |
| base_smolvlm2_500m | **ALL** | 30 | 23.3% | 10.0% | 66.7% | 2.53 | 2.29 | 0 |
