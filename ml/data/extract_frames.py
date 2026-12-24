"""Pick good training frames out of phone videos.

Put videos in one folder per mode:
    data/raw/videos/currency/  bus/  medicine/  text/  scene/

Run:
    python ml/data/extract_frames.py
    python ml/data/extract_frames.py --every 0.5 --max-per-video 20

For every video, the script:
  1. splits the video into short windows (default 0.5 s),
  2. keeps only the sharpest frame in each window (sharpness = variance of the Laplacian),
  3. drops frames that are too blurry or too dark,
  4. drops frames that look almost the same as the last kept frame (difference hash),
  5. saves the frames as JPG and adds one row per frame to data/train_pool/frames.csv.

frames.csv keeps the source video name, so train/val split can be done per video:
frames from the same video are near-duplicates and must never sit in both train and val.
Videos already listed in frames.csv are skipped (use --force to redo them).

To use only part of a video (e.g. cut out people's faces), add a row to
data/train_pool/video_trims.csv:  source_video,start_s,end_s,reason
    scene/IMG_9754.MOV,0,23,last part is close-ups of classmates' faces

These frames are TRAINING data only. Never put test-set objects/shots here.
"""

import argparse
import csv
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
VIDEO_DIR = ROOT / "data" / "raw" / "videos"
OUT_DIR = ROOT / "data" / "train_pool"
TRIMS_FILE = "video_trims.csv"  # inside the output folder; optional
MODES = ["currency", "bus", "medicine", "text", "scene"]
VIDEO_EXTS = {".mp4", ".mov", ".m4v", ".avi", ".mkv", ".3gp"}
CSV_FIELDS = ["image_path", "mode", "source_video", "time_s", "sharpness",
              "brightness", "question", "expected_answer", "keywords", "notes"]


def sharpness(gray):
    """Higher = sharper. Blurry images have few strong edges, so low Laplacian variance."""
    return float(cv2.Laplacian(gray, cv2.CV_64F).var())


def dhash(gray, size=8):
    """64-bit difference hash: similar images give similar bit patterns."""
    small = cv2.resize(gray, (size + 1, size), interpolation=cv2.INTER_AREA)
    return (small[:, 1:] > small[:, :-1]).flatten()


def hash_distance(a, b):
    """Number of bits that differ (0 = same picture, 64 = totally different)."""
    return int(np.count_nonzero(a != b))


def resize_long_side(img, max_side):
    h, w = img.shape[:2]
    scale = max_side / max(h, w)
    if scale >= 1:
        return img
    return cv2.resize(img, (int(w * scale), int(h * scale)), interpolation=cv2.INTER_AREA)


def extract_from_video(video_path, mode, out_root, args, start_s=0.0, end_s=float("inf")):
    """Return a list of CSV rows for the frames kept from one video (only start_s..end_s)."""
    cap = cv2.VideoCapture(str(video_path))
    if not cap.isOpened():
        print(f"  !! cannot open {video_path.name} (unsupported codec?) - skipped")
        return []
    fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
    window = max(1, int(round(fps * args.every)))  # frames per window
    img_dir = out_root / "images" / mode
    img_dir.mkdir(parents=True, exist_ok=True)

    rows = []
    last_hash = None
    stats = {"blurry": 0, "dark": 0, "duplicate": 0}

    def try_keep(score, frame, idx):
        """Apply the quality filters to the best frame of a window; save it if it passes."""
        nonlocal last_hash
        gray = cv2.cvtColor(resize_long_side(frame, 640), cv2.COLOR_BGR2GRAY)
        bright = float(gray.mean())
        if score < args.min_sharpness:
            stats["blurry"] += 1
            return
        if bright < args.min_brightness:
            stats["dark"] += 1
            return
        h = dhash(gray)
        if last_hash is not None and hash_distance(h, last_hash) < args.min_change:
            stats["duplicate"] += 1
            return
        last_hash = h
        # Keep a small copy in memory; saving happens after the whole video is read.
        kept.append((score, bright, resize_long_side(frame, args.max_side), idx))

    kept = []
    best = None  # (sharpness, frame, frame_index) of the sharpest frame in the current window
    index = 0
    while True:
        ok, frame = cap.read()
        if not ok or index / fps > end_s:
            break
        if index / fps < start_s:
            index += 1
            continue
        # Score on a small grey copy: fast, and comparable across 1080p / 4K videos.
        score = sharpness(cv2.cvtColor(resize_long_side(frame, 640), cv2.COLOR_BGR2GRAY))
        if best is None or score > best[0]:
            best = (score, frame, index)
        index += 1
        if index % window == 0 and best is not None:
            try_keep(*best)
            best = None
    if best is not None:
        try_keep(*best)
    cap.release()

    # Too many good frames? Pick them evenly across the video, so the cap doesn't cut off the end.
    if len(kept) > args.max_per_video:
        picks = np.linspace(0, len(kept) - 1, args.max_per_video).round().astype(int)
        kept = [kept[i] for i in sorted(set(picks))]

    for score, bright, frame, idx in kept:
        time_s = idx / fps
        out_path = img_dir / f"{video_path.stem}_{int(time_s * 1000):07d}ms.jpg"
        cv2.imwrite(str(out_path), frame, [cv2.IMWRITE_JPEG_QUALITY, 92])
        rows.append({
            "image_path": out_path.relative_to(out_root).as_posix(),
            "mode": mode,
            "source_video": f"{mode}/{video_path.name}",
            "time_s": f"{time_s:.2f}",
            "sharpness": f"{score:.1f}",
            "brightness": f"{bright:.1f}",
            "question": "", "expected_answer": "", "keywords": "", "notes": "",
        })

    print(f"  {video_path.name}: {index} frames read, kept {len(rows)} "
          f"(dropped blurry {stats['blurry']}, dark {stats['dark']}, "
          f"duplicate {stats['duplicate']})")
    return rows


def load_rows(csv_path):
    if not csv_path.exists():
        return []
    with open(csv_path, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def save_rows(csv_path, rows):
    csv_path.parent.mkdir(parents=True, exist_ok=True)
    with open(csv_path, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=CSV_FIELDS)
        writer.writeheader()
        writer.writerows(rows)


def load_trims(path):
    """{'scene/IMG_9754.MOV': (0.0, 23.0)} from video_trims.csv (empty if the file is missing)."""
    if not path.exists():
        return {}
    with open(path, newline="", encoding="utf-8") as f:
        return {r["source_video"]: (float(r["start_s"] or 0), float(r["end_s"] or "inf"))
                for r in csv.DictReader(f)}


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--videos", type=Path, default=VIDEO_DIR, help="folder with one subfolder per mode")
    p.add_argument("--out", type=Path, default=OUT_DIR, help="output folder (images/ + frames.csv)")
    p.add_argument("--every", type=float, default=0.5, help="window length in seconds (max 1 frame per window)")
    p.add_argument("--max-per-video", type=int, default=20, help="cap so one long video doesn't dominate")
    p.add_argument("--min-sharpness", type=float, default=60.0, help="Laplacian variance below this = blurry")
    p.add_argument("--min-brightness", type=float, default=25.0, help="mean grey level (0-255) below this = too dark")
    p.add_argument("--min-change", type=int, default=6, help="dHash bits (of 64) that must differ from the last kept frame")
    p.add_argument("--max-side", type=int, default=1280, help="resize saved frames so the long side is at most this")
    p.add_argument("--force", action="store_true", help="re-extract videos already in frames.csv")
    args = p.parse_args()

    out_root = args.out
    csv_path = out_root / "frames.csv"
    rows = load_rows(csv_path)
    done = {r["source_video"] for r in rows}
    trims = load_trims(out_root / TRIMS_FILE)

    if not args.videos.is_dir():
        print(f"No video folder at {args.videos}. Create it with subfolders: {MODES}")
        return
    unknown = [d.name for d in args.videos.iterdir() if d.is_dir() and d.name not in MODES]
    if unknown:
        print(f"Note: ignoring folders {unknown}; use one of {MODES}")

    total_new = 0
    for mode in MODES:
        mode_dir = args.videos / mode
        if not mode_dir.is_dir():
            continue
        videos = sorted(v for v in mode_dir.iterdir() if v.suffix.lower() in VIDEO_EXTS)
        if videos:
            print(f"[{mode}] {len(videos)} video(s)")
        for video in videos:
            key = f"{mode}/{video.name}"
            if key in done and not args.force:
                print(f"  {video.name}: already extracted - skipped")
                continue
            if key in done:  # --force: delete this video's old frames first
                for r in rows:
                    if r["source_video"] == key:
                        (out_root / r["image_path"]).unlink(missing_ok=True)
                rows = [r for r in rows if r["source_video"] != key]
            start_s, end_s = trims.get(key, (0.0, float("inf")))
            if key in trims:
                print(f"  {video.name}: using only {start_s:g}-{end_s:g} s (video_trims.csv)")
            new = extract_from_video(video, mode, out_root, args, start_s, end_s)
            rows.extend(new)
            total_new += len(new)

    save_rows(csv_path, rows)
    print(f"\nAdded {total_new} frames. Total in pool: {len(rows)} -> {csv_path}")


if __name__ == "__main__":
    main()
