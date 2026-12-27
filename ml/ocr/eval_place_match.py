"""Does the place-name list fix OCR mistakes? Uses OCR text that is already saved (OCR is not run again).

Part 1, synthetic images (data/synthetic/ocr_check.csv): try several thresholds. For each one count
  right  the labelled place was found
  wrong  a name was returned that is not on the board (worse than silence for a blind user)
  Bus boards that also show an origin or 'via' place are left out of 'wrong': labels.csv does not list those.
Part 2, real test photos (results/ocr_tamil.csv, PaddleOCR rows): Tamil keyword score before and after,
  with the limits fixed from part 1.
Part 3, the long list (data/town_names.csv): how close must a near miss be? Every fourth town is left out of the list and
  plays "a town that nobody knows"; it must not be announced as another one. For 500 other names one letter is spoiled.

Usage: python ml/ocr/eval_place_match.py
"""

import csv
import random
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "ml" / "ocr"))
sys.path.insert(0, str(ROOT / "ml" / "baseline"))
from place_match import PLACES_CSV, SURE, THRESHOLD, TOWNS_CSV, PlaceMatcher, clean, is_tamil  # noqa: E402
from score import is_correct  # noqa: E402
from tamil_ocr_test import tamil_keywords  # noqa: E402

SYN = ROOT / "data" / "synthetic"


def read_csv(path):
    with open(path, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def tamil_words_only(text):
    return " ".join(w for w in text.split() if is_tamil(w))


def score_threshold(job):
    """Count right and wrong places on the synthetic images for one threshold."""
    threshold, tamil_only = job
    labels = {r["image_path"]: r for r in read_csv(SYN / "labels.csv")}
    matcher = PlaceMatcher(threshold=threshold)
    places = {clean(row["english"]) for _, row in matcher.names}
    right = has_place = wrong = checked = 0
    for r in read_csv(SYN / "ocr_check.csv"):
        lab = labels[r["image_path"]]
        answer = clean(lab["expected_answer"])
        text = tamil_words_only(r["ocr_text"]) if tamil_only else r["ocr_text"]
        found = matcher.find(text)
        # The labelled place, if it is in our list (notices like NO SMOKING are not)
        target = {clean(k) for k in lab["keywords"].split(";")[-1].split("|")} & places
        if target and ("kind=road" in lab["notes"] or lab["mode"] == "bus"):
            has_place += 1
            right += any(clean(m["english"]) in target for m in found)
        if lab["mode"] == "text" or "layout=dest" in lab["notes"]:
            checked += 1
            wrong += any(not any(n and n in answer for n in (clean(m["english"]), clean(m["tamil"]))) for m in found)
    return (f"| {threshold:.2f} | {right}/{has_place} ({100 * right / has_place:.0f} %) "
            f"| {wrong}/{checked} ({100 * wrong / checked:.1f} %) |")


def part1():
    thresholds = (1.0, 0.9, 0.85, 0.8, 0.75, 0.7)
    with ProcessPoolExecutor(max_workers=4) as pool:  # thresholds are independent, so run 4 at a time
        for title, tamil_only in (("Tamil + English OCR text", False), ("Tamil OCR words only", True)):
            print(f"\nSynthetic, {title}\n| Threshold | Right place | Images with a wrong name |\n|---|---|---|")
            for line in pool.map(score_threshold, [(t, tamil_only) for t in thresholds]):
                print(line)


def part2(threshold):
    keywords = {r["image_path"]: r["keywords"] for r in read_csv(ROOT / "data" / "test_set" / "labels.csv")}
    matcher = PlaceMatcher(threshold=threshold)
    before = after = n = 0
    print(f"\nReal test photos, threshold {threshold}")
    for r in read_csv(ROOT / "results" / "ocr_tamil.csv"):
        if r["engine"] != "paddle":
            continue
        found = matcher.find(r["text"])
        print(f"  {r['image_path'].split('/')[-1]:24s}",
              ", ".join(f"{m['ocr']} -> {m['english']} ({m['score']})" for m in found) or "-")
        kw = tamil_keywords(keywords[r["image_path"]])
        if kw:
            n += 1
            # Only names matched from Tamil letters count here; English on the sign must not help.
            fixed = r["text"] + " " + " ".join(m["tamil"] for m in found if m["from_tamil"])
            before += bool(is_correct(r["text"], kw))
            after += bool(is_correct(fixed, kw))
    print(f"Tamil keyword exact: before {before}/{n}, after {after}/{n}")


def spoil(name, rng):
    """One letter is wrong (60 %), missing (25 %) or too much (15 %), as OCR does it."""
    letters = "கஙசஞடணதநபமயரலவழளறனாிீுூெேைொோ்" if is_tamil(name) else "abcdefghijklmnopqrstuvwxyz"
    i, kind = rng.randrange(len(name)), rng.random()
    return name[:i] + (rng.choice(letters) if kind > 0.25 else "") + name[i if kind > 0.85 else i + 1:]


def score_town_limit(limit):
    """limit: how alike a near miss to the long list must be; None = without the long list."""
    rng, matcher = random.Random(1), PlaceMatcher(town_list=limit is not None)
    by_hand = {r["english"] for r in read_csv(PLACES_CSV)}
    towns = [r for r in read_csv(TOWNS_CSV) if r["english"] not in by_hand]
    unknown = {r["english"] for r in towns[::4]}
    matcher.names = [(name, row) for name, row in matcher.names if row["english"] not in unknown]
    for _, row in matcher.names:
        if row["english"] not in by_hand:
            row["maybe_from"] = limit
    names = [(n, r["english"]) for r in towns for n in (r["tamil"], r["english"]) if n]
    wrong = sum(bool(matcher.find(n)) for n, town in names if town in unknown)
    spoiled = [(spoil(n, rng), town) for n, town in rng.sample([x for x in names if x[1] not in unknown], 500)]
    answers = [({m["english"] for m in matcher.find(text)}, town) for text, town in spoiled]
    right, silent = sum(found == {town} for found, town in answers), sum(not found for found, _ in answers)
    return (f"| {limit or 'without the long list'} | {wrong} of {sum(town in unknown for _, town in names)} "
            f"| {right} / {silent} / {500 - right - silent} |")


def part3():
    print("\n| Limit for the long list | Unknown towns announced as another one | 500 names, one letter spoiled: right / silent / wrong |")
    print("|---|---|---|")
    with ProcessPoolExecutor(max_workers=4) as pool:
        for line in pool.map(score_town_limit, [None, 0.85, 0.9, 0.95, 1.0]):
            print(line)


if __name__ == "__main__":
    part1()
    part2(SURE)       # only names spoken as sure
    part2(THRESHOLD)  # plus names spoken as "maybe"
    part3()
