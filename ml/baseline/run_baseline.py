"""Run a vision-language model over the test set and save its answers.

Example (Mac, from the project folder, with the virtual environment active):

    python ml/baseline/run_baseline.py \
        --labels data/test_set/labels.csv \
        --model HuggingFaceTB/SmolVLM2-500M-Video-Instruct \
        --backend transformers \
        --out results/base_smolvlm2_500m.csv

Then score it with ml/baseline/score.py.
"""

from __future__ import annotations

import argparse
import csv
import os
import platform
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from backends import make_backend  # noqa: E402
from prompts import MODES, prompt_for  # noqa: E402

OUT_FIELDS = [
    "image_path", "mode", "prompt", "answer", "expected_answer", "keywords",
    "latency_s", "model", "backend", "machine",
]


def read_labels(path: Path) -> list[dict]:
    with open(path, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    if not rows:
        raise SystemExit(f"No rows in {path}. Run make_labels.py first and fill it in.")
    for need in ("image_path", "mode"):
        if need not in rows[0]:
            raise SystemExit(f"{path} is missing the '{need}' column.")
    return rows


def resolve_image(root: Path, rel: str) -> Path:
    p = Path(rel)
    return p if p.is_absolute() else (root / p)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--labels", default="data/test_set/labels.csv")
    ap.add_argument("--model", default="HuggingFaceTB/SmolVLM2-500M-Video-Instruct")
    ap.add_argument("--backend", default="transformers", choices=["transformers", "mlx", "llamacpp", "dummy"])
    ap.add_argument("--out", default=None, help="Output CSV (default: results/<model>_<backend>.csv)")
    ap.add_argument("--modes", default=",".join(MODES), help="Comma-separated modes to run")
    ap.add_argument("--limit", type=int, default=0, help="Only run the first N images (0 = all)")
    ap.add_argument("--max-new-tokens", type=int, default=96)
    ap.add_argument("--device", default="auto", help="transformers: auto, mps, cuda or cpu; llamacpp: auto or cpu")
    ap.add_argument("--mmproj", default=None, help="llamacpp only: GGUF file of the picture part")
    args = ap.parse_args()

    labels_path = Path(args.labels).resolve()
    root = labels_path.parent
    rows = read_labels(labels_path)
    wanted = {m.strip() for m in args.modes.split(",") if m.strip()}
    rows = [r for r in rows if r["mode"].strip() in wanted]
    if args.limit:
        rows = rows[: args.limit]

    safe_model = args.model.replace("/", "__")
    out = Path(args.out or f"results/{safe_model}_{args.backend}.csv")
    out.parent.mkdir(parents=True, exist_ok=True)

    print(f"Loading {args.model} with the {args.backend} backend ...", flush=True)
    t0 = time.perf_counter()
    backend = make_backend(args.backend, args.model, device=args.device, mmproj=args.mmproj)
    print(f"Loaded in {time.perf_counter() - t0:.1f} s. Running {len(rows)} images.", flush=True)

    machine = f"{platform.system()} {platform.machine()}"
    done = 0
    with open(out, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=OUT_FIELDS)
        w.writeheader()
        for i, r in enumerate(rows, 1):
            img = resolve_image(root, r["image_path"])
            if not img.exists():
                print(f"[{i}/{len(rows)}] SKIP missing image: {img}")
                continue
            mode = r["mode"].strip()
            prompt = prompt_for(mode, r.get("question", ""))
            t = time.perf_counter()
            try:
                ans = backend.answer(str(img), prompt, max_new_tokens=args.max_new_tokens)
            except Exception as e:  # keep going; record the error
                ans = f"ERROR: {type(e).__name__}: {e}"
            dt = time.perf_counter() - t
            w.writerow({
                "image_path": r["image_path"], "mode": mode, "prompt": prompt, "answer": ans,
                "expected_answer": r.get("expected_answer", ""), "keywords": r.get("keywords", ""),
                "latency_s": f"{dt:.3f}", "model": args.model, "backend": args.backend,
                "machine": machine,
            })
            f.flush()
            done += 1
            short = ans.replace("\n", " ")[:80]
            print(f"[{i}/{len(rows)}] {mode:8s} {dt:6.2f}s  {os.path.basename(str(img))}: {short}")

    print(f"\nSaved {done} answers to {out}")
    print(f"Next: python ml/baseline/score.py {out}")


if __name__ == "__main__":
    main()
