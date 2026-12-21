# 0202: Animal Stations: Turn the Egg, the egg minigame

Date: 2026-12-21. Status: proposed (every number is a first guess, not playtested).
Tasks: STATION-369. Follows 0180 (the training minigames), whose shape it copies.

## What it is

A hatching egg can be turned at its nest. Press the nest's prompt while the egg is still hatching: a window opens on a
barn at dusk, the egg stands in its straw and rolls to one side twelve times in about twenty seconds. An arrow lights
the side a moment before (0.8 s) and a ring closes on it; the player taps that side (A or D, the left and right arrows,
or the left or right half of the screen) as the egg rolls. A good run warms the egg: a share of its hatch time comes off.

## Facts (what the code does)

- `BroodGames` (pure, `src/shared`) makes the course from a seed (12 rolls, 1.25 to 1.75 s apart, never three the same
  way in a row), judges taps (`WINDOW` 0.4 s either side of a roll counts; within `TIGHT` 0.15 s is a full point, else
  0.6; the wrong side loses that roll; a tap with no roll near is a stray and costs 0.03 of a point), and grades the
  score (0 to 1): Perfect from 0.9, Great 0.7, Good 0.45, Okay 0.2.
- The server never takes a score. `brood_start(k)` checks the egg may be turned and that the player stands within 24
  studs of its nest, and answers on the "brood" message with a seed. `brood_end(sent)` replays the inputs with
  `BroodGames.replay`, refuses a run that ended sooner than its own course could (the same rule as 0180) and then asks
  `StationProgress.brood` for the grade's share.
- `StationProgress.brood(p, k, warm, now)`: the egg must be hatching, not a starter egg (`quick`), not already due; one
  turn per egg every `BROOD_EVERY` (30 minutes); at most `BROOD_CAP` (30%) warmth in all. The share is stored on the egg
  as `warm`, with `tended` (when it was last turned).
- `dueAt` takes `warm` off the hatch time as a share (`ceil(hatchSeconds x (1 - warm))`), then walks the boost windows
  as before. A share, not seconds off `since`, so the Brooder and a hatching boost (0094) count for the rest of the wait
  as they do for an egg that was never turned.

## Draft numbers (for SHANNON)

| Grade | Share of the hatch time taken off |
|---|---|
| Perfect | 10% |
| Great | 7% |
| Good | 4% |
| Okay | 2% |

Each egg once per 30 minutes, 30% at the most. A 12-hour egg given three Perfect runs a day hatches 3.6 hours sooner;
a 10-minute egg, 3 minutes. It is the small pleasant thing to do while an egg hatches, not a way round hatch times.

## Save

Two optional fields on a hatching egg (`HeldEgg.warm`, `HeldEgg.tended`), cleaned by `sanitize` (only a started,
non-starter egg keeps them; `warm` is clamped to the cap) and sent to the client in `public` (the client's own `dueAt`
needs `warm`). No `VERSION` bump: an older server loads such a save and ignores the two fields (it would show the egg
as unturned and lose the warmth, which is the whole harm).

## Requests and messages (remote contract)

- `brood_start(k: int 1..100)` and `brood_end(sent: string, at most 1,500 characters of digits, colons and commas)`.
- The "brood" fx message: `{ k, seed }` (a course to play), then `{ k, score, warm, earned, due, next }`.
- A run's state is held per player on the server and cleared when they leave.

## Known limits

- A script that reads the course from the seed could play it perfectly; it is bounded by the 30-minute wait per egg and
  the 30% cap, the same limit as the training games (0180).
- Not checked by the server: how steadily a run was played. The grade is the replay's, nothing else.

## Checkpoint for SHANNON

1. Are 10 / 7 / 4 / 2% and the 30-minute wait right? (Recommended: keep; it is the only knob.) If rejected: change
   `BroodGames.GRADES`, `BROOD_EVERY` and `BROOD_CAP`; nothing else moves.
2. Should the Workboard's egg and economy cards (`le_`, `ec_`) be read against it? Not done in this change.
