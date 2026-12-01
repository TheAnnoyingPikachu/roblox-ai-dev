# 0140: The hub's models, as SHANNON picked them

Date: 2026-12-01. Status: accepted (SHANNON). Task: STATION-219.

## Context

Decision 0139 built the smaller hub with four landmarks, most of them placeholders made of parts. SHANNON marked the
build renders on the Workboard's Map tab and said "go ahead and build the new hub with these marked choices!".

## Decision

- Picked (Love it): the Moon Gate (Wave Portal), the Cascade (Watering Hole), the Parcel Blossom (Gift Tree), the Sun
  Wheel (Daily Wheel), the Open Present (Daily Gifts), the Old Baobab (Market Tree), the Painted Wagons (caravan), Two
  Seats (Trading Post), the Sun Temple (Egg Sanctuary), the Victors' Stand (Hall of Fame), and the Top 100 board, notice
  board, campfire, teleporter, and paths and lamps as shown. The other version of each was marked No.
- SHANNON's note on the whole hub: "no animals in the middle, except for the statue ofc". The plaza's nine animals are
  gone; the month's rainbow animal is the only one there.
- After seeing it in the game's layout SHANNON asked: "make the hall of fame face towards the center and also make the
  caravans and stuff bigger as they are quite small". The Victors' Stand faces the middle; the caravan stands at 1.5
  times its model (it was 0.8), in a clearing of its own between the tree and the road north; "and stuff" was read as the
  rest of the market: the tree with its stalls, and the Trading Post, at 1.3.
- The models are `hub_*` (`tools/blender/stations/assets/hub.py`, from `scenes/hub_landmarks.py`); a big one is cut
  into several that stand at the same spot. Each is built round its own origin and stood by `World.luau`.

## Consequences

- Fact: the Victors' Stand is north of the road to the Egg Sanctuary; nothing stands on the road itself, so the avenue of
  decision 0139 is now a plain road.
- Fact: the Trading Post is Two Seats, 41 studs in front of the tree, so the tree's hollow says "Market Tree".
- Fact: the weekly trader is not a feature, so the caravan's board says "Caravan" and no animal keeps shop there.
- Fact: the notice board is written on both faces, because players walk in behind it.
- Fact: eggs 6 to 12 of the Egg Sanctuary stand under glass for everyone; a dome does not lift at a player's own wave.
- Fact: the Daily Wheel does not turn, and the campfire's and thrones' seats cannot be sat on.
- Fact: the stone lions are the game's Lion, thinned and painted as stone.
- Fact: fifteen models were uploaded twice: the first bake left faces too small to bake black.
- Assumption: about 210,000 triangles in the hub is light enough for a phone. Not measured on one. In Studio, with two
  other windows open, the view over the whole hub ran at 35 frames a second and a view away from it at 40.

## If rejected

Revert STATION-219: the hub is decision 0139's placeholders with the plaza of decision 0095.
