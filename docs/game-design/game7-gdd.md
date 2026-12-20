# Animal Stations (game 7): design framework

Status: being readied for a public beta (13 December 2026). The pitch and "Not built yet" describe the game as it is;
"The pieces" and "Built" below are the record of the framework stage, and where they differ, the later decisions are
right (0111 onward). Every number is a draft.

## Pitch

Hatch animals from eggs, train their six stats at your ranch, and send a team of three plus a Titan against the
Hexbound. There are 9 species in 43 versions on skinned models; eggs open as you go further (by your best wave; in the
campaign, by beating a region's boss). Your ranch is your base and a long tycoon; the hub is a shared plaza. Two battle games
are in the build: everyone plays Rumble Turns, the turn-based campaign of ten regions of ten battles (decisions 0161
to 0167; open to every player since 13 December 2026, `StationConfig.RUMBLE_OPEN`), and the older real-time wave fights
(alone or with friends) are still reachable as Rift Dive. Decision 0199 (proposed) replaces Rumble Turns' card combat
with Wheel Duel v5. Saves and sounds are built. A server holds 9 players, a ranch each.

## The pieces

- **Animals:** a small African beta pool of 8 species (`game7-animals.md`). Each has a role
  (Attack, Defence, Utility), a group (pack or solitary) and a rare variant, always legendary
  or mythic (decision 0037; the Lion, the Elephant, the Jackal and the Cheetah have one of each, decisions 0050 to 0053); a normal animal is never above epic. The Elephant is the Titan:
  legendary, a rare hatch from the Golden Egg (there is no legendary-only egg). The egg overhaul
  (decision 0056): a variant is a drop of its own, listed with its chance in the eggs that hatch
  it and likelier in the higher eggs; the Meadow and Wild Eggs are open from the start, the rest
  unlock by player level (Safari 5 to Crown 85; SHANNON, 2026-11-24, was by wave). Each egg has its own set and at most seven rare finds;
  how rare a hatch is shows when it opens, not in the vendor (decision 0078).
- **Stats:** six, each with one job in a wave fight:

| Stat | Job |
|---|---|
| Speed | attack speed: how fast an attack happens |
| Stamina | the delay between attacks |
| Strength | damage |
| Mana | how much each attack charges the power attack |
| Health | HP |
| Defence | cuts incoming damage |

- **Stat levels:** every stat has a level up to 70, and a maxed stat is doubled. Species still
  matter: a stat's value is the species' number grown by its level. On hatch every stat starts
  at a level from 1 to 15 (a 15 is 1 in 90), with a 1 in 10,000 jackpot of one stat at 70.
  Any hatch comes out in a rainbow coat 1 time in 200 (decision 0058): 5% more of every stat.
- **Training:** in real time at the ranch, also while you are away. Every level takes a little
  longer than the last: two minutes for level 1, about a day for level 61 and two days for
  level 70 (about three weeks for one stat). Training enhancements will shorten this. Each of
  the six training grounds trains one animal at a time, and that animal is seen there at its
  work: running laps, lifting, swimming lengths, reading, soaking, bracing (decision 0066). The
  kit moves with it: the barbell rides its back, the ram swings at it (decision 0067).
- **Team:** three animals in any mix, plus one Titan in its own fourth slot.
- **Wave fights:** on a clock and decided by the server. Attack animals hit harder, Defence
  animals draw the enemies' hits and take less, Utility animals heal. Pack and solitary animals
  get group bonuses.
- **Eggs, rarities and coats (decision 0110):** twelve eggs up to the Crown Egg at player level 85, the
  last five dropping variants only; nine rarities set by power (every variant epic or higher, up to
  celestial); ten coats (Prismatic +30% every stat, Gilded more XP, Rainbow 1 in 500, ...).
- **Shared fights (decision 0108):** up to three players fight a wave together on the Legion's
  battlefield, a castle in the mountains up the road north of the hub, through the wave portal. Everyone standing in the portal
  when a wave starts joins. The crowd grows with each player but less than a wave each, every player is
  paid as alone, each has a camera behind their own team, and the boon is voted.
- **Waves:** 300 waves of enemy teams (decision 0107) that grow 3% a wave to wave 100 and then
  steeply, in health and strength only, to the last, with a dragon boss every
  tenth. The enemies are the Hexbound (decision 0040), evil magic knights, archers, mages, ogres and
  dragons, not animals (`game7-enemies.md`). Clearing a wave pays coins.
- **Player level:** from XP, and XP comes from everything: hatching and creature level-ups now;
  waves, daily, weekly and monthly login tracks and gear levels when they exist.
- **Places:** the hub (a plaza made as a place to gather: a fire pit ringed by benches, a market, a
  cafe, a stage, a green with a meeting tree and a pond, decision 0064) and one ranch per player, each a map of
  its own far from the hub and every other ranch (decisions 0151, 0157): the homestead in an oasis in the middle (open,
  with no fence: the herd's meadow inside a ring path, and the buildings to upgrade round it, decision 0072), each
  training ground in a valley of its own behind a named gate (Salt Flats, the Rock Basin, Lagoon Falls, Crystal
  Mountain, Whitestep Springs, Sentinel Ridge), the Windmill on a bluff, the Trophy Lodge on a crag, the Titan's Den
  in the north mountains, the War Camp on a mesa by the way in, and one valley kept for later, mountains all round.
  A teleporter beyond the homestead's gate (and the one in the hub) lets a player choose the hub, their own ranch or
  anyone else's in the server. The road north out of the hub leads to the Legion's battlefield, where the waves are
  fought (decision 0108).

## Words

"Level" means three things, so use: **wave** (the 300 levels), **stat level** (0 to 70) and
**player level**.

## Built

- The cheetahs (decision 0053): the Cheetah and the Lightning Cheetah have new faceted models, and the
  Fire Cheetah, with painted flames and a mane of flame, is the Cheetah's legendary variant (twist
  strength).
- The jackals (decision 0052): the Jackal and the Pharaoh Jackal have new faceted models with a
  textured hide, and the Sphinx Jackal, in a pharaoh's headdress with folded wings, is the Jackal's
  mythic variant (twist speed).
- The elephants (decision 0051): the Elephant and the Frost Mammoth have new faceted models with a
  textured hide, and the War Elephant, with a cannon on its back, is the Elephant's legendary variant
  (twist strength).
- The lions (decision 0050): the Lion and the Sun Lion have new faceted low-poly models, and the
  Shadow Lion is the Lion's legendary variant (twist speed).
- Fight presentation, rhythm (decision 0048): every animal has its own power attack, the killing blow
  freezes and plays in slow motion, and the camera cuts in on the killing blow.
- Fight presentation, slice 2 (decision 0048): every animal has its own attack (jackal snap, cheetah
  swipe, tortoise slam, meerkat jab, flamingo whip, lion pounce, elephant stomp, rhino charge), the
  survivors cheer when the fight ends, and a defeated animal is thrown back before it falls.
- Fight presentation, slice 1 (decision 0048): hits throw sparks and a shock disc, freeze for a
  blink, flinch harder on power hits and punch the camera; archers and mages fire a visible arrow or
  bolt; the fight button reads "Skip the fight". Display only.
- The Hexbound enemies in game (decision 0042): five models with their own animations and a dark
  glow each.
- The battle arena (decisions 0045, 0046; replaced by the battlefield, decision 0108): a walled stone pit about 190 studs long with a gatehouse,
  braziers, banners, statues, cages and bones, a dais for the team, the Hexbound's gate that the
  enemies walk out of, a violet dusk that fades in as you walk in, a fight camera and a wave title.
- The Breach (decision 0047): behind the gate, a scorched road to a vast, half-broken portal ring the
  Hexbound tore open, with detailed demon heads and carved columns on the arena's structures.
- A Home button on the bottom bar teleports a player to their ranch.
- A new UI (decision 0044): a bottom bar (Animals, Waves), card-style sheets with animal and
  enemy portraits, a player card with level, XP, coins and samples, laid out for phone, tablet and
  desktop.
- Real wave fights (decision 0043): the wave gate at the arena's entrance lists the waves open to
  you; the server decides the fight with your team, pays coins, XP and samples, and the arena
  replays it with health bars and damage numbers. One fight at a time; a loss costs nothing.

- Pure, tested rules in `src/shared`: `StationConfig`, `StationRules` (hatch, stat levels,
  training time), `BattleRules` (wave fights), `LevelRules` (waves, rewards), `StationProgress`
  (the saved profile: coins, XP, animals, team, Titan, training).
- Server: saves, egg buying at the stalls, team and training requests, ranch assignment and
  teleports. Client: coins and level, and the Animals panel.
- World: the hub with its wave arena canyon and three ranch islands, as simple placeholders.
  SHANNON has said the world is right for now.
- The ranch tycoon (decisions 0034, 0072): nine upgrades bought in the ranch menu (opened at the Ranch House door) with coins and
  samples. Ranch House: animals training at once (2 to 6). Barn: animals you can keep (10 to 80).
  Training Grounds: training speed (100% to 200%). Hatchery: eggs hatching at once (3 to 10). Egg
  Cellar: eggs stored (8 to 48). Brooder: hatching speed (100% to 200%). Windmill: coins an hour
  (60 to 2,500), held at the mill up to eight hours' worth until you collect them. Trophy Lodge: coins from waves (100% to 150%).
  Titan's Den: the Titan's stats in a wave (100% to 120%). Every level changes how the ranch looks.
- The Fishing Hole (decision 0159, draft numbers): a jetty on the oasis pond's bank and a ranch upgrade, fishing power
  100% to 250% (a bait bucket of 3 to 8, a wider reel zone, luckier catches). Cast from the end of the jetty (one bait;
  one comes back every 10 minutes), hook the bite, reel the catch in on the reel bar: coins, samples, charms and eggs up
  to a Golden Egg, never fish. Six looks, from rotten planks to a gold-trimmed pier.
- Eggs (decision 0036): bought from the egg vendor on the ranch into the egg storage; the player
  chooses which to hatch, as many at once as the Hatchery has nests; they take 1 minute to 4 hours,
  less with the Brooder; a finished egg is opened by
  hand at the hatchery. A gear vendor's stall stands ready for gear.
- A model for every animal and its variant (decisions 0033, 0037): sixteen jointed models that
  share the same moves (idle, walk, attack, magic attack). A player's animals walk the roaming
  area of their ranch. Each egg type has its own model, and opening one plays a hatching
  animation before the animal steps out of its nest.

## Not built yet

- Gear (not designed, no vendor until it exists), and more to do on the hub's plaza.
- Ranch and hub music, and the game's own fight tracks and hit sounds (decision 0121 answers 22 to 24).
- Translation (decision 0121 answer 43).
- Trading is built and switched off; no Robux product is on sale.
- Rumble Turns for everyone: waiting on its check in Studio and on a phone.
- Fights between players.
