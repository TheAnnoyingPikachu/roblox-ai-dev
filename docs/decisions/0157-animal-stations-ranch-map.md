# 0157: The ranch as a whole map: every training ground in a valley of its own, the outer buildings on landmarks

Date: 2026-12-03. Status: accepted (SHANNON) for the look; the layout numbers are Claude's. Task: STATION-246.
Replaces the Dune Oasis layout of decision 0151 (its solo ranches, sites, lazy writing and teleport menu stay).

## Context

SHANNON asked for the ranch to become "a map turned into a ranch like slime rancher instead of a map build around a
ranch", with a place for each structure, "mainly the training grounds. like a rock basin for strength and a crystal
mountain for mana", then "land marks for appropriate things within reason like the windmill up high somewhere".
Thirteen concept renders went on the Workboard's Map tab (section `ranch_world`, cards `rw_*`, Blender, the game's own
models). SHANNON: "i like this, go ahead and make it the new ranch look".

## Decision

The layout is `src/shared/ValleyMap.luau`, in the ranch's own plan (x to its right, z away from its teleporter). It is
the concept's, mirrored into that plan, at about 0.85 of its size so that it fits the 1,020 studs a ranch's land reaches.

- **The middle.** The homestead stands in an oasis, as before, with the oasis pond 300 studs to its north-east. A ring
  road 150 studs out runs round it; the homestead's two ways out (62 and 110 degrees, unchanged, so Ranch.luau's
  buildings stay clear) and the road to the teleporter meet it. A ring of dunes 400 studs out closes the oasis.
- **Six valleys,** split by rock ridges and closed by mountains about 300 studs high from 700 studs out. Each holds a
  training ground at the end of a path straight out from the ring road, through a gate in the dunes with the valley's
  name on it:

  | Ground | Valley | Out, angle | Its floor |
  |---|---|---|---|
  | Speed Track | Salt Flats: a white pan ringed by hoodoos | 590, 13 | 4 below the homestead |
  | Strength Yard | The Rock Basin: red rock benched like a quarry, an arch, a balanced boulder | 540, 208 | 32 below |
  | Swim Pool | Lagoon Falls: a lagoon under a cliff with a waterfall, palms | 520, 322 | 8 below |
  | Magic Library | Crystal Mountain: a 470-stud violet peak, glowing crystals, a ledge for the library | 540, 160 | 112 up |
  | Healing Spring | Whitestep Springs: white terraces with hot pools and steam | 520, 108 | 32 up |
  | Guard Yard | Sentinel Ridge: a green table ringed by an old fort's ruins, pines | 520, 62 | 52 up |

- **Landmarks** (`ValleyMap.LANDMARKS`). The Windmill stands on Windy Bluff (80 up) and the Trophy Lodge on Champion's
  Crag (60 up), each at the head of a ridge, reached by a path up a spur. The Titan's Den is dug into a knoll at the
  foot of the north mountains, 650 studs out, framed by two tusks. The War Camp's Armory, Banners and Drums stand round
  a parade ground on Drum Mesa (24 up), by the way in from the teleporter, ringed with torches. One valley is left empty
  for later: a "Room to Grow" board on its plot and a sealed gate in the mountains behind it. The Ranch House, Barn,
  Hatchery, Egg Cellar and Brooder stay on the homestead, where they are used most.
- **Every path can be walked.** A path is level past the ring road, then slopes to its place's height and is level
  again for its last 46 studs, where the land comes to that height. Its steepest is 0.55 (29 degrees), up to the
  Windmill. The spec checks every path, that every ground and landmark is level, dry, inside the wall and clear of the
  others, the den's knoll, the teleporter road and that the mountains close the map all round.
- **Each valley has its own ground.** New terrain kinds: `salt` (Salt), `redrock` (Sandstone, coloured red), `terrace`
  (Limestone, white), `crystal` (Concrete, violet), `savanna` (Mud, the hub's golden grass), `rock` (the mountains, and
  everything above 140), `snow` (above 300). Only the ranches use Sandstone, Concrete, Limestone, Salt and Snow as
  terrain, so recolouring them changes nothing else. Basalt and Slate were tried first: their textures show navy
  whatever their colour. The dunes' steep faces are now Sand like the rest of them.
- **Unchanged:** the 12 sites 2,200 apart, the land written on the first owner's arrival (`World.land`), the wall
  (now 720 round the homestead), the teleporter 200 south of the homestead, `World.areaFrame` and the name boards at
  `World.AREA_GATE` (now where each path leaves the ring road).

## Facts, assumptions, open points

- Fact: the spec and all 874 tests pass; the land, its paths and its water were checked in Studio (STATION-246).
- Fact: writing one ranch's land now takes about 2.8 seconds in Studio (1.1 for the oasis): the land's height is
  about 2.3 microseconds a point, roughly 6 milliseconds of each frame it is written in, still eight blocks a frame.
  It happens once a ranch, when its first owner arrives. Ranch 1 holds about 2,750 parts at level 0.
- Assumption: walking to the furthest ground (about 600 studs at 16 studs a second) takes about 40 seconds. If that
  feels long, a teleport pad at each gate is the cheap fix.
- Open (the concept's idea, not built): each valley's gate starting shut, opened by that ground's first upgrade, so the
  map opens up as the player grows.
