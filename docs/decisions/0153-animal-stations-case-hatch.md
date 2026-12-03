# 0153: Opening an egg is a case spin; hatches go to the barn

Date: 2026-12-03. Status: built (STATION-241).

## Context

SHANNON (2026-12-03): "the animals need to stop spawning and walking into the center, just send them straight to the
barn, and the hatch animation should be a sort of case spin, and then each stat should also have the same casino style
spin when it shows you what random number it drops from 1 to 15 and a special animation for the illusive lvl 70 stat,
do it in forge and make it very epic please"; then "the animal should not physcially pop out the egg, opening an egg
should start the wheelspin scene where you see all the randomly rolled stats and such". Asked whether a new animal
should still join a team with room, SHANNON picked "Barn always": the intro's starter eggs still join. After
seeing the first build (gold marquee frames, rays behind every card): "this is very good, slight issue is the
animals are off center and the design is a bit much, can you make it less like flashy and more in line with the
rest of the UI? and when you open an egg the animal spin section should extend downwards to reveal the stat
rollers".

## Decision

- **Rule**: `StationProgress.crack` puts the animal in the barn. Only an egg marked `quick` (the intro's three
  starter eggs, decision 0116) still puts its animal in the team (or the Titan's slot) while there is room, so a new
  player has a team for the first wave. Every other animal is put in the team from Animals.
- **World**: nothing hatches in the world. The egg leaves its nest when it opens (as before); no animal stands in the
  nest and walks to the pen. The server no longer sends the nest or the egg's colours.
- **Scene** (`stations-client/HatchSpin.luau`): one sand panel with an ink outline and the menus' header band
  ("Opening Dusk Egg", Skip on the right), over the menus' backdrop, opening like a menu:
  1. A case strip: 44 white cards (the menus' cards, tinted by rarity) in a recessed band, each the animal's square
     picture (aimed at the middle of its model's box, `Portrait`'s `centre`) over its rarity; drawn from the egg's own
     animals, its variants on three cards in ten (a show, not the odds), the egg's rarest drop just past the winner. It
     spins about 5.4 s past a sun-coloured line with a notch above and below, with a tick per card and a drum riser,
     lands at a random spot on the hatched animal's card and slides it to the line; the others fade into the band and
     a rarity chip with its name, then its odds and coat, pop in under the strip. Epic and up add a fanfare.
  2. The drawer: the panel grows downwards (a paper flick) and shows six white slot cards, one per stat, that roll
     1 to 15 and stop left to right, each with a clunk; 10 and up are coloured (rare blue, epic purple, gold for 15)
     and tint their card, 13 and up ring. An intro starter has no rolled levels: its panel never opens a drawer.
  3. The jackpot (a stat at level 70, 1 in 10,000 hatches): its reel spins on alone, faster and shaking, under a
     riser; then the crown crest slams down over the panel with the 70 on it, gold rays, "JACKPOT!", a shower of coins,
     a short shake and the jackpot fanfare. The reel then shows 70 in gold. The one flashy moment left.
  4. The end, under the panel: "Add to my team" (opens Animals on it) or "Keep in the barn"; an intro starter says
     "Joined your team". It closes itself after 14 s. Eggs still open one at a time: the next waits for the scene.
- **Skip** jumps to the end, but never past the jackpot's moment; the sounds it jumps over are not played.
- **Art and sound**: the panel, cards and slots are the HUD's own shapes (`Style.panel`, `Style.card`, `Style.chip`).
  ForgeGUI (SHANNON: "do it in forge") made the jackpot's crest and rays and eight sounds published to SHANNON's
  Roblox account (spin, tick, riser, land, epic, stat, high, jackpot). The first build's ForgeGUI reel frame, slot
  frame, card frame and pointer are uploaded but unused (asset register). The sounds' volumes are matched by their
  loudness in a Studio recording: at 0.5 the land and a plain stat stop were a seventh of the riser.
- **Pictures on the strip**: only the cards in the window hold a picture, and a card leaving gives its picture to one
  coming in, so a spin clones about a window's worth of models (two Studio GPU hangs while every card had its own).

## Facts and assumptions

- Fact: the stat levels on screen are the save's (`trained`), rolled by `StationRules.hatch` when the egg was bought;
  the scene decides nothing.
- Assumption: a slot reel stopping at 1 to 15 in that order of colours reads as "low to high" without a legend.
- Not checked: the scene on a phone (it scales to fit, about 0.65 on a 890 x 400 landscape phone), and the sounds by
  ear (their balance was measured, not heard).

## Not yet

A sound per rarity tier, the scene for eggs won as prizes (they go to the egg storage and open here like any egg).
