# 0180: Animal Stations: training minigames and the Fossil Dig

Date: 2026-12-13. Status: proposed (the owner asked for the games; every number is a first guess, not playtested).
Tasks: STATION-316, STATION-317, STATION-318.

## Training games

One at each ground, from a prompt on it, while an animal trains there: Lane Weave (Speed), Heave! (Strength),
Stroke and Breathe (Stamina), Rune Echo (Mana), Healing Bubbles (Health), Shield Block (Defence).

- A run takes time off that ground's training: Perfect 5:00, Great 3:40, Good 2:30, Okay 1:00, else nothing.
- Once an hour for each ground. A run that earns nothing does not start the hour. Play again any time.
- The server sends a seed, the screen sends back what was pressed and when, and the server replays it with the same
  pure rules (`TrainGames`). It refuses a log no screen could send, and a run that ends sooner than its own clock.
- Known limit: a script can read the course from the seed and play it perfectly. The hourly limit bounds what that
  earns (30 minutes an hour over all six).

## Fossil Dig

A roped pit on the spare valley's plot: a 6 x 5 grid with five buried bones.

- Brush (1 dig, takes one layer), Pick (1 dig, clears, cracks a bone), Hammer (3 digs, clears a plus, cracks).
- 18 digs, plus one for every 20 Strength levels of the player's best animal, up to 7 more.
- Three digs a UTC day. Each bone pays as it comes up, in wave pays (`StationRewards.wavePay`): 0.3 whole, 0.1
  cracked; all five whole add 0.5 and 3 samples. At most 2 wave pays a dig, 6 a day.
- The server holds the skeleton. Leaving loses the dig in progress; its day's count is already spent.

## Save and requests

- New save fields `played` (ground to time) and `dug` (day, count). `VERSION` is not raised.
- New requests `play_start`, `play_end`, `dig_start`, `dig_cell`; new messages `play`, `dig`.

## Not done

- Not tried on a phone or a gamepad.
- The pit is about 520 studs from home and has no Travel entry.
- The brush, pick and hammer icons were drawn by the studio (ForgeGUI ran out of credits); the dirt is drawn in code.
