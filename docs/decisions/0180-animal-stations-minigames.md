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

A camp on the open sand just outside the ranch gate (the owner: "in a space of the existing desert area",
`ValleyMap.DIG`): a 6 x 5 pit of 5-stud squares with five buried bones, dug in the world, not on a screen. You walk
on the squares and dig the lit one (the mouse's, else the one before you) by clicking or tapping it, or with F or R2;
Q or L2 changes tool. Found bones fly to a skeleton on a plinth, which wakes when all five are up whole. Each
client draws its own pit, bones and skeleton (`HudDig`); the camp's fixed parts are `Valley.dress`'s.

- Brush (1 dig, takes one layer), Pick (1 dig, clears, cracks a bone), Hammer (3 digs, clears a plus, cracks).
- 18 digs, plus one for every 20 Strength levels of the player's best animal, up to 7 more.
- Three digs a UTC day. Each bone pays as it comes up, in wave pays (`StationRewards.wavePay`): 0.3 whole, 0.1
  cracked; all five whole add 0.5 and 3 samples. At most 2 wave pays a dig, 6 a day.
- The server holds the skeleton, and refuses a dig asked for more than 60 studs from your camp. Leaving loses the dig in progress; its day's count is already spent.

**Not open yet** (SHANNON: it goes into the live game before it is finished): `StationConfig.DIG_OPEN` is false, a barrier
reading UNDER CONSTRUCTION stands across the camp's way in, and only the owner's `dig_start` is answered
(`dig_closed` for everyone else).

## Save and requests

- New save fields `played` (ground to time) and `dug` (day, count). `VERSION` is not raised.
- New requests `play_start`, `play_end`, `dig_start`, `dig_cell`; new messages `play`, `dig`.

## Not done

- Not tried on a phone or a gamepad.
- The camp has no Travel entry: it is about 100 studs from the gate.
- Visitors see an owner's camp with the pit covered, not the dig under way.
- A Fossil Egg as the only way to the dinosaur animals (the owner's ask) waits on which animals it holds.
- The brush, pick and hammer icons were drawn by the studio (ForgeGUI ran out of credits); the pit is built from parts.
