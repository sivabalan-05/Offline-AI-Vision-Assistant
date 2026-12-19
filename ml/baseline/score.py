"""Score result CSVs from run_baseline.py and print a comparison table.

Scoring rule (simple and transparent, so it is easy to explain in the viva):
  - The labels file has a 'keywords' column, e.g.  "500|five hundred; rupee|rs|₹"
  - Groups are separated by ';'. Alternatives inside a group are separated by '|'.
  - An answer is CORRECT when every group has at least one alternative in the answer.
  - An answer is ABSTAIN when the model says it is not sure / cannot read.
    (Abstaining is safer than a wrong answer, so it is reported separately.)

Usage:
    python ml/baseline/score.py results/base.csv [results/finetuned.csv ...] [--md results/summary.md]
"""

from __future__ import annotations

import argparse
import csv
import re
import statistics
from collections import defaultdict
from pathlib import Path

ABSTAIN_PATTERNS = [
    r"\bnot sure\b", r"\bcannot\b", r"\bcan't\b", r"\bunable\b",
    r"\bnot visible\b(?!.*\b\d)", r"\bno text\b", r"\bunclear\b",
]


def norm(s: str) -> str:
    s = (s or "").lower()
    s = s.replace("₹", " rupees ").replace("rs.", " rupees ").replace("inr", " rupees ")
    s = re.sub(r"(?<=\d),(?=\d)", "", s)       # 1,000 -> 1000
    s = re.sub(r"\s+", " ", s)
    return s.strip()


def parse_keywords(kw: str) -> list[list[str]]:
    groups = []
    for g in (kw or "").split(";"):
        alts = [norm(a) for a in g.split("|") if a.strip()]
        if alts:
            groups.append(alts)
    return groups


def contains(answer: str, keyword: str) -> bool:
    """True if the keyword appears in the answer.

    A keyword with digits must match a whole number: "100" is NOT found in "1000",
    and "56" is NOT found in "1566". Otherwise a model that writes "10000000..."
    would be scored correct for 10, 100 and 1000 rupee notes.
    """
    if any(ch.isdigit() for ch in keyword):
        return re.search(r"(?<!\d)" + re.escape(keyword) + r"(?!\d)", answer) is not None
    return keyword in answer


def is_correct(answer: str, keywords: str) -> bool | None:
    groups = parse_keywords(keywords)
    if not groups:
        return None  # not scorable (no keywords given)
    a = norm(answer)
    return all(any(contains(a, alt) for alt in alts) for alts in groups)


def is_abstain(answer: str) -> bool:
    a = norm(answer)
    return any(re.search(p, a) for p in ABSTAIN_PATTERNS)


def score_file(path: Path) -> tuple[str, dict]:
    stats = defaultdict(lambda: {"n": 0, "scored": 0, "correct": 0, "abstain": 0, "lat": [], "err": 0})
    model = path.stem
    with open(path, newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            model = r.get("model") or model
            for key in (r["mode"], "ALL"):
                s = stats[key]
                s["n"] += 1
                ans = r.get("answer", "")
                if ans.startswith("ERROR:"):
                    s["err"] += 1
                    continue
                try:
                    s["lat"].append(float(r.get("latency_s") or 0))
                except ValueError:
                    pass
                c = is_correct(ans, r.get("keywords", ""))
                if c is not None:
                    s["scored"] += 1
                    s["correct"] += int(c)
                    if not c and is_abstain(ans):
                        s["abstain"] += 1
    return model, stats


def fmt_table(results: list[tuple[str, str, dict]]) -> str:
    lines = [
        "| Model | Mode | Images | Accuracy | Abstained | Wrong | Mean latency (s) | Median latency (s) | Errors |",
        "|---|---|---|---|---|---|---|---|---|",
    ]
    for label, model, stats in results:
        order = [m for m in ("currency", "medicine", "bus", "text", "scene") if m in stats]
        order += [m for m in stats if m not in order and m != "ALL"] + ["ALL"]
        for mode in order:
            s = stats[mode]
            if s["scored"]:
                acc = f"{100 * s['correct'] / s['scored']:.1f}%"
                ab = f"{100 * s['abstain'] / s['scored']:.1f}%"
                wrong = f"{100 * (s['scored'] - s['correct'] - s['abstain']) / s['scored']:.1f}%"
            else:
                acc = ab = wrong = "n/a"
            mean = f"{statistics.mean(s['lat']):.2f}" if s["lat"] else "n/a"
            med = f"{statistics.median(s['lat']):.2f}" if s["lat"] else "n/a"
            name = f"**{mode}**" if mode == "ALL" else mode
            lines.append(f"| {label} | {name} | {s['n']} | {acc} | {ab} | {wrong} | {mean} | {med} | {s['err']} |")
    return "\n".join(lines)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("files", nargs="+", type=Path)
    ap.add_argument("--md", type=Path, default=None, help="Also save the table as Markdown")
    args = ap.parse_args()

    results = []
    for p in args.files:
        model, stats = score_file(p)
        results.append((p.stem, model, stats))
    table = fmt_table(results)
    print(table)
    print("\nAccuracy = correct / images with keywords. 'Abstained' = said not sure (safe).")
    if args.md:
        args.md.parent.mkdir(parents=True, exist_ok=True)
        args.md.write_text("# Baseline results\n\n" + table + "\n", encoding="utf-8")
        print(f"Saved {args.md}")


if __name__ == "__main__":
    main()
