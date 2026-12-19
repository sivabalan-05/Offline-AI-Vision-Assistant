# Data Collection Guide

There are two photo sets:

| Set | When | Size | Purpose |
|---|---|---|---|
| **Test set** | Phase 1 (now) | 20–30 photos | Measure the base model *before* fine-tuning. **Never used for training.** |
| **Training set** | Phase 2 | 300–500 photos per category | Fine-tune the model with QLoRA |

Keep them separate. If a photo is in the test set, don't use it (or a near-identical shot) for training,
otherwise the results in the report are not honest.

---

## Phase 1 test set (take these now)

Use your **iPhone 17 Pro** (normal camera, no zoom unless stated). Aim for this mix:

| Folder | Photos | What to shoot |
|---|---|---|
| `currency/` | 8 | ₹10, ₹20, ₹50, ₹100, ₹200, ₹500 notes (front and back), one folded, one in low light |
| `medicine/` | 6 | Different strips/boxes (e.g. paracetamol, a vitamin, an antibiotic); include one with small expiry text |
| `bus/` | 5 | Town/state buses showing route number boards; front and side boards; one from far away |
| `text/` | 6 | Tamil shop boards, English boards, mixed Tamil+English, a printed notice |
| `scene/` | 5 | Street with a pole or parked bike, stairs, a doorway, a crowded footpath, a room |

### Shoot like a blind user would (important)
Half of the photos should be **imperfect on purpose**, because that is the real use case:
- slightly tilted or off-centre
- a bit blurry
- low light (evening, indoor)
- part of the object cut off
- finger partly in the frame

The other half should be clear, normal photos.

### Safety
- Bus photos: stay on the footpath; never step into the road for a photo.
- Don't photograph people's faces up close; crowds in the background are fine.
- Use your own or family medicines; no need to buy any.

---

## Filling in labels.csv

After `python ml/baseline/make_labels.py`, each photo has a row. Fill in two columns:

- **expected_answer**: the true answer in plain words.
- **keywords**: what must appear in a correct answer, used for automatic scoring.
  - Separate *required* parts with `;`
  - Separate *alternatives* with `|`
  - Lowercase is fine; `₹`, `Rs.` and `rupee` are treated the same.

### Examples

| mode | expected_answer | keywords |
|---|---|---|
| currency | 500 rupees | `500\|five hundred` |
| currency | 200 rupees | `200\|two hundred` |
| medicine | Dolo 650, 650 mg, expiry 08/2027 | `dolo; 650; 08/2027\|aug 2027\|august 2027` |
| bus | Route 23A to Puducherry bus stand | `23a; puducherry\|pondicherry` |
| text | "மருந்தகம்" (pharmacy) | `மருந்தகம்\|pharmacy` |
| scene | Pole on the left, road ahead | `pole; left` |

In the CSV, type a plain `|`. The backslash in the table above is only needed for this page's formatting.

Tips:
- Keep keywords short and specific. `500` is better than `500 rupees note`.
- For Tamil text, put the Tamil word and its English meaning as alternatives.
- Leave `question` empty to use the standard prompt for that mode.
- Use `notes` for things like "low light", "blurry", "far away". These help the analysis later.

---

## Phase 2 training set (preview)

Detailed instructions come in Phase 2. In short:

| Category | Target | Notes |
|---|---|---|
| Currency | 400+ | every denomination, both sides, old and new series, folded, worn, low light |
| Medicine strips/boxes | 400+ | many brands; close-ups of name, strength and expiry |
| Bus route boards | 300+ | LED and painted boards, day and night, different distances |
| Tamil/English signboards | 400+ | shops, streets, notices, mixed scripts |

Public datasets (Indian currency, Tamil scene text) will be added to reduce how many photos you need,
and a cloud model will draft labels that you only check and correct.
