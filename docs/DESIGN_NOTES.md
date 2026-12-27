# Design Notes

Decisions and reasoning agreed during planning. Read this before changing the architecture.

## 1. Two-stage pipeline (main speed upgrade over the base paper)
- Stage 1, always on: a tiny detector (YOLO26n) + image-quality check runs on the live camera feed.
- Stage 2, on demand: the fine-tuned VLM runs only on the one best captured frame.
- Simple tasks get fast paths: currency uses a small classifier (target < 1 s even on Samsung M31);
  medicine/text try fast OCR first and use the VLM only when needed.
- **Tamil is always read by OCR, never by the VLM** (baseline, Dec 2026): SmolVLM2's tokenizer has no Tamil
  vocabulary (~2 tokens per Tamil character vs ~0.3 for English) and no base model read one Tamil word.
  OCR engine: PaddleOCR PP-OCRv5 mobile (Tamil recogniser), ~12.5 MB; Tesseract fails on photos of signs.
  OCR words are fuzzy-matched to a list of place names / bus stops to fix 1–2 letter mistakes
  (see `results/ocr_tamil_analysis.md`).
- Base paper (Smol-VL-BLV) runs the full VLM on every frame: ~27 s/frame on a Samsung A55 CPU.

## 2. How a blind user "takes a photo" (guided capture)
- No shutter button: the camera is always live.
- Aiming guidance: beeps get faster as the object nears the centre (like a parking sensor) + vibration when centred.
- Auto-capture when the object is centred, sharp and well lit; otherwise say "hold still" / "too dark, turn on flash?".
- Triggers: voice command, double-tap anywhere, volume button, shake. Must work with TalkBack and VoiceOver.
- Chest-mount / lanyard mode for walking (bus and hazard modes).
- Motivation: VizWiz (CVPR 2018) showed blind users' photos are often blurry, dark, badly framed or have a finger over the lens.

## 3. Working distance per mode (camera range)
| Mode | Range |
|---|---|
| Medicine strip | 10–25 cm (phones can't focus closer than ~8–10 cm) |
| Currency | 15–40 cm |
| Documents | 20–40 cm |
| Signboards | 1–10 m |
| Bus route board | 3–15 m |
| Scene / obstacles | 1–5 m |

Rule: text needs ~15–20 px letter height in the image the model sees. The VLM downsizes input to ~512–1024 px,
so for far text use **detect-then-crop**: find the board in the full-resolution frame, send only the crop to the VLM.
This extends reading range ~3–4×. Also: optical zoom on bus mode, burst capture (pick sharpest), auto flash at night.
Report experiment: accuracy vs distance, with and without crop, day vs night.

## 4. Dataset strategy (we do NOT label every object)
- The base VLM already recognises common objects zero-shot.
- Fine-tune only the gaps where general models fail in India: rupee notes, Tamil text/signboards,
  bus route boards, medicine strips. ~300–500 photos per category.
- Use public datasets where possible (Indian currency, Tamil scene text, VizWiz) + augmentation
  (blur, low light, tilt, crop, finger occlusion).
- **AI-assisted labelling:** a large cloud vision model drafts labels → Sivabalan verifies/corrects →
  small model is fine-tuned. Same teacher-student idea as the base paper's distillation.
- Unknown objects: give a general description + "not sure, please verify". Never guess on medicines/money.
- Personal objects (future): few-shot embedding matching ("my keys", "my medicine box") without retraining.
- Google Lens has no public API and scraping breaks its terms: not used. An official cloud vision API may be an
  **optional** online fallback for unknown objects, only with user consent; the core app stays offline.
- Test set (Phase 1) is never used for training.

## 5. Extra modules (required in this project)
**G. Obstacle & hazard alert**
- YOLO26n detects obstacles (poles, vehicles, people, steps, open drains, parked bikes). The ready-made model knows
  80 COCO classes (person, bus, car, motorcycle, chair ...); poles, steps, open drains and route boards need fine-tuning.
  It can miss obstacles, so the app supports a white cane and never replaces it;
  Depth Anything V2 Small estimates distance from the single camera.
- Voice + vibration warnings, e.g. "Pole ahead, one metre, slightly left"; prioritise by distance and danger;
  suppress repeated warnings for the same object.

**H. Medicine reminder & verification**
- Schedule set by voice (user or family). Reminder announced at the time (now an English notification; speaking it aloud is still open).
- User scans the strip → read name, strength, expiry → compare with schedule →
  "correct tablet" / "different medicine" / "expired". Log each dose. All local (SQLite), offline.

## 6. Device tiers
| Device | Tier | Notes |
|---|---|---|
| iPhone 17 Pro | High | Main demo phone; full VLM fast |
| iPhone 12 | Older (4 GB) | VLM works, slower |
| Samsung Galaxy M31 | Budget Android (Exynos 9611) | Weaker than the base paper's A55; rely on fast paths, use 256M VLM |
- The fine-tuned 256M VLM runs on all phones (2026-12-27). The 500M was worse on the 50 real photos (20 right, the 256M 26).
- Results table per device vs base paper's ~27 s is a key result for the report.

## 7. Safety rules
- Confidence score on every answer; low confidence → "not sure, please verify / recapture".
- Medicines: verify name, strength and expiry separately before speaking. Never speak an expiry date or strength
  that OCR did not also read: every base VLM invented expiry dates in the baseline.
- Most important info first (note value, bus number, hazard).
- Everything on-device; images never leave the phone (except the optional, consented cloud fallback).

## 8. Platform
- Flutter app, one codebase for Android, iOS and Windows.
- VLM on phone: llama.cpp (GGUF 8-bit, see `results/finetuned_summary.md`). Detector/depth: LiteRT / ONNX Runtime (Android GPU, Windows), Core ML (iPhone).
- The screen is English only. The voice speaks Tamil, English, Malayalam or Hindi: first the device's own voice, else our
  recorded clips (Tamil, Malayalam), else English. Verify the Tamil voice on each device.
- On a computer the camera stands still, so the user moves the note: "up" and "down" change places. It cannot vibrate, so it
  plays one low tone for each raised line of a note. Windows cannot repeat a reminder, so 14 days are set each time the app opens.
- iPhone install via Xcode + free Apple ID; Android via APK sideload.
