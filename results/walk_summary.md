# Walk (obstacle alert): how good is it? (2027-01-02)

Nothing was trained. Two finished models are used: **Depth Anything V2 Small** (metric, indoor version, 8-bit, 34 MB) says how far away each
point is, and **YOLO26n** (10 MB) gives the obstacle a name. Our part is the rule between them: `ml/walk/path.py`, in the app
`app/lib/walk/path.dart`.

## Test pictures
SANPO (Google, CC BY 4.0): people walking in streets and parks with a camera on the chest that also measures distances. The walks were split into two
halves. Half A was used to choose sizes and limits, half B only for the final test. Rooms: 109 photos of NYU Depth V2, only for measuring.

## The app's own code, on walks it was not tuned on
126 pictures of half B (`walk_photos_app.csv`), cut to the shape of an upright phone. "Warned" means: seen nearer than 3 m.

| Nearest thing in the way (measured) | Pictures | Warned |
|---|---|---|
| nearer than 1.5 m | 1 | 1 |
| 1.5 to 2.5 m | 6 | 6 |
| 2.5 to 3.5 m | 14 | 10 |
| 3.5 to 4.5 m | 5 | 0 |
| further, or nothing within 6 m | 100 | 6 (false warnings; one of them shows real steps going up) |

In 19 pictures the app could not recognise the way. **There are only 7 pictures with something nearer than 2.5 m, so "7 of 7" is not proof.** The same rule in
three directions per picture (Python) gives more cases: 79 % of 29 obstacles at 1.5 to 2.5 m, 58 % of 53 at 2.5 to 3.5 m, false warnings in 5 % of 255
free directions. In rooms: 89 % of 132 nearer than 1.5 m, 83 % of 94 at 1.5 to 2.5 m, but 45 % false warnings in the 47 free directions.

## Seven walks, one picture per second (134 pictures, 2 minutes)
`walk_films_app.csv`. Nothing was nearer than 2.5 m in these walks, so they only show false warnings. The app spoke of an obstacle 3 times, all wrong and all in one
walk with very blurred pictures. In another walk it said "I cannot see the way" twice although the pavement was clear.

## What we learned
- The "outdoor" depth model learned from car cameras. For a walking person it says 2.3 times too far, the indoor one only 1.03 times. Too far is dangerous, so we
  use the indoor one.
- A smaller picture (196 x 336) is faster, but gives 12 to 13 % false warnings instead of 7 %.
- Blurred pictures give wrong distances. Leaving out blurred pictures was tried and dropped: it also lost real obstacles.

## Limits that must be said to users
- **It misses** steps, kerbs, holes, glass and thin things. It supports the cane and never replaces it. It never says that the way is free.
- The pictures are from streets in the USA, not from India. No blind person has tried it.
- The distance is an estimate: it assumes a phone at chest height and a usual camera lens.
- The speed on a phone is not measured.

## Repeat the measurement
`python ml/tests/test_walk.py` (artificial streets) · `app/tool/walk_check_test.dart` (the app's code on pictures) · `python ml/walk/score_walk.py` (the table).
