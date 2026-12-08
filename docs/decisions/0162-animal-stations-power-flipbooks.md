# 0162: Power-attack flipbooks in Rumble Turns

Date: 2026-12-06. Status: proposed (built for SHANNON to watch in the greybox). Task: STATION-254.

## Context

SHANNON asked (2026-12-05) for the Lava Rhino's small, medium and huge power attacks as cutscenes that play in any
place: on a "greenscreen" over the battle, or in "a thematic domain". From the concepts SHANNON picked the clear look for
the small and medium and the domain for the huge, kept the sizes and lengths, and said yes to uploading them. Then:
"can you do this for two more creatures so i can see it play it in the new combat mode". The Workboard's Gameplay
answers already ask for this: `gp_cutscene` "all" (every power attack gets a cutscene) and `gp_speed` "yes" (x2 and
skip while attacks play).

## Facts (tried in Studio, 2026-12-05, with the rhino's 35 uploaded sheets)

- `ContentProvider:PreloadAsync` with the sheets' id strings reported Failure for every one; with ImageLabels holding
  them it reported Success.
- An ImageLabel loads only while it is drawn: one with `Visible = false` or `ImageTransparency = 1` never loaded (319
  blank steps of 18 sheets), and changing a label's `Image` blanked it for frames.
- One label per sheet, the ones not on show kept as 2 x 2 px at transparency 0.99 inside the picture, the one on show
  swapped in by size: no blank frame, and the film ended on time while Studio ran between 15 and 60 fps (the frame is
  stepped by `os.clock()`).
- A 1024 x 856 sheet is about 3.5 MB in memory: the 6 s film holds its 18 (about 63 MB) while it plays, and a turn
  with a ★, a ★★ and a ★★★ card holds 35 sheets (about 120 MB) from GO until each has played.
- In a battle (2026-12-06) a book loaded at GO showed every sheet loaded when its turn came. The HUD's root is scaled
  (a UIScale), so the picture is sized in fractions of the screen, never in pixels.
- Pinned (2026-12-06, STATION-260, a real turn and each clear book played alone): the Lion's Solar Flare and the
  Flamingo's Flame Quills stood on their hidden animal's place from its side shot (feet at about 0.63 of the screen
  height, x about 0.33); the picture's bottom is under the play-by-play by about 0.03 of the screen in a 700 u high
  Studio window and clear of it at 1920x1080.

## Decision

- **The books.** Three animals, the card players of the test team a fresh save gets (`WaveShow.team("mythics")`), each
  with a ★, ★★ and ★★★ book: Lava Rhino (Cinder Gore, Magma Eruption, Caldera Crash), Sun Lion (Solar Pounce, Solar
  Flare, Sunfall) and Phoenix Flamingo (Flame Quills, Firebird, Rebirth). 2, 3.5 and 6 s at 24 fps; the hit lands at
  frame 19, 34 and 82 and holds there 3, 4 and 5 frames. The ★ and ★★ are clear (a see-through background), the ★★★
  brings its domain (SHANNON's picks for the rhino, kept for all three). The ★★ of each is the animal's own spell
  (Magma Eruption, Solar Flare, Firebird). No foe is in a film: each hits toward a point, and the battle's own bars
  show the damage after.
- **Made free.** Rendered in Blender from the game's own models, posed by the game's own posing code
  (`tools/blender/stations/moves/rig.py`), by scripts outside the repo (`sahara-guardian/cutscenes`: `powers.py` and a
  `powers_<animal>.py` each). Packed as sheets of 2 x 4 frames of 512 x 214 (a 2.39:1 picture) on 1024 x 856 (clear
  as PNG, domain as JPEG), uploaded through Studio to SHANNON's account, one register row a book.
- **Data.** `src/shared/PowerFlipbooks.luau` (pure, with a spec) holds every book by the model's asset name
  (`StationRules.assetOf`), and is written by `cutscenes/gen_flipbooks.py` from the uploads' ids. Coats share their
  animal's books.
- **Timing, the contract between server and client.** A fired card whose animal has a book holds `impact / fps`
  seconds, lands its hits, then holds the rest of the film and 0.35 s (`PowerFlipbooks.timing`). The server plays no
  3D spell for it; the client plays the book and waits the same time, starting the film after the server's 0.15 s
  lead-in to every event. A card without a book keeps its spell and its 2.2 s. The `rumble` message and the router
  actions do not change.
- **The play-by-play keeps the server's time.** It waited 0.15 s more than the server on every event (`TAKES` already
  held the lead-in) and 2.35 s more on a wasted card, so it fell behind during a turn and the turn's end message cut
  off its last lines; a turn's later films would have hit after their damage showed. It now waits exactly the server's
  time for each event.
- **Playback** (`stations-client/Flipbook.luau`, used by `HudRumble`). At GO the books of the plan's cards start
  loading while the presses run. A fired card's book plays over the battle, under the play-by-play, its x2 and Skip
  buttons and the card's title (`SUN LION · SOLAR FLARE ★★`). x2 doubles its pace, Skip ends it, leaving the battle ends it.
  The server's holds and the play-by-play's waits count frame by frame at the current speed, so x2 pressed in the middle
  of a film speeds both up at once and the hits stay on the impact frame (a single `task.wait(s / speed)` kept the old
  speed to its end).
  A clear (★, ★★) book plays pinned over its own animal (STATION-260, decision 0163's checkpoint question 17): the
  camera takes the animal's side shot, the whole team is hidden while it plays (the attacker's place is the film's,
  and a teammate a step nearer the camera would fill half the frame), and every frame `PowerFlipbooks.pin` puts the
  frame's `PIN` point (0.2, 0.8: where the animal stands in a clear film) on the model's feet, sized by its height on
  screen. No blur, no darkening, no bars: the battle around it stays as it is. The card's title sits just over the
  picture, or just under the meter when the picture's top is up under it. A domain (★★★) book covers the screen,
  black bars above and below. A book is freed once it has played; a wasted card's at the next GO or when the battle
  closes. At most one book an animal loads in a turn. (Until STATION-260 a clear book played full screen and blurred
  (size 14) and darkened the battle behind it; `Flipbook` still does that for a clear book played without `place`.)

## Assumptions (change any at the checkpoint)

- A coat plays the base animal's book (I told SHANNON a tinted silhouette layer could cover all ten coats; not built).
- The Titan's combo, and every animal without books, keeps its 3D spell.
- The damage numbers float under the film; the bars show the result when it ends.
- A ★★★ adds 6.5 s to a turn at x1. Over a turn of three fired cards that is up to 13 s of film.

## Questions for SHANNON (the checkpoint)

1. **Waves too?** Recommended: not yet. Wave fights run on a clock with three players; a 6 s film would stop
   everyone's fight. If rejected: play the ★ and ★★ as clear overlays in waves, never the ★★★.
2. **Which animals next.** Each animal is about 30 minutes of rendering and 35 uploads. Recommended: the three
   starters (Jackal, Tortoise, Meerkat), then the Titans.
3. **Sound.** None yet. Recommended: one whoosh, one hit and one rumble per size, reused by every animal.
4. **The clear look's backdrop.** Built (STATION-260): none; the ★ and ★★ play pinned over their hidden animal from
   its side shot. Seen in Studio (2026-12-06): the Solar Flare's impact frames carry a faint dark fill across the
   cell, which shows on the arena floor as a soft rectangle with hard edges; a re-render without it removes it. If
   rejected: full screen again with blur 14 and 15% darker (one call, `place` left out).
5. **Phones.** A turn's books load at GO, up to about 120 MB. Recommended: try it on a phone before release. If it is
   too much there: half-size sheets for small screens (another upload of every book).

## Consequences

- Rumble Turns' fired cards of these three animals last 2.5, 4 and 6.5 s at x1 (2.35 s before).
- A new book is: render, pack, upload, `gen_flipbooks.py`, a register row. Nothing in the game's code changes.
- Animals without books are unchanged.

## Amendment (2026-12-07, STATION-270): every film side-on over the battle, hitting its foes

SHANNON, after watching the books in a battle: "make it so the 3 star ones dont have the domain, play them over the
battlefield so it looks like the creature is actually doing the attack on the enemies", "when youre selecting a
creature and attacking you cannot see your other creatures", then "do the side on camera, make the attack renders
ready to be used during the battles".

- **Decision.** All nine books are rendered again in the clear look from the same animations (same lengths and hit
  frames), each from one steady shot: level, square to the charge, from the animal's right, no cuts, no shake, no
  depth of field, framed to hold the whole attack (the body over every frame, the effects, the hit) with room round
  it. The packer fades each cell's edge to clear over its outer 5 %, so an effect the frame cuts does not end in a
  hard line over the battle. The earlier clear and domain sheets stay uploaded and registered, unused. The
  Questions' "domain" answers above no longer hold for the ★★★.
- **Decision.** A book carries its `reach` (how far ahead of its first frame's feet the hit lands, in the animal's
  heights) and its own `pin` (where the first frame's feet are in the picture, and the picture's height in the
  animal's). The game starts the film that reach short of the middle of the foes the card hits, at their depth and
  on the animal's own ground, and moves the camera level and square to the battle, as far off as puts the picture at
  0.6 of the screen at field of view 48: the distance the film was rendered from, so its hit lands on the foes. With
  no foe hit (a heal) the film starts on the animal's feet.
- **Decision.** Teammates no longer step out (decision 0163's action camera hid them in a team animal's close-up and
  the presses' side shot, and every film hid the whole team). Now only a model standing in front of the one shown, and
  over it on screen, fades to 60 %; in a film only the film's own animal is hidden.
- **Fact** (Studio, 2026-12-07): in the Rhino's side shot the Flamingo stands nearer the camera, 9.0 studs off the
  line to the Rhino; the old test (its own half-size, 8.2) left it solid over the Rhino's back. The new test adds the
  shown animal's half-size at the blocker's depth.
- **Fact** (powers.py, measured): the hits land 0.9 to 1.7 heights ahead for the ★, 4.4 to 5.5 for the ★★ and 3.2 to
  8.3 for the ★★★; the pictures are 2.2 to 7.4 of the animal's heights tall.
- **Fact** (Studio, 2026-12-07): at Caldera Crash's hit frame the film's hit fell at screen x 971, y 466, the three foes
  at x 978 to 1000, y 446 to 478; Solar Pounce's pounce landed on the Shadow Archer it struck.
- **Assumption.** The foes stand on the +X side of the battle's centre, the side camera's right, where every film
  charges. Only team cards play films; a foe's would need its picture mirrored.
- **Assumption.** A ★★★ that travels 8 heights shows its animal small (about an eighth of the screen's height): the
  price of the whole charge and its hit in one steady shot.

## Amendment, 2026-12-07: the team out of a film's way, and a staged Caldera Crash (STATION-271)

SHANNON, 2026-12-07: "when the attack happens can we hide the other creatures? could you also do the lava rhinos big
attack with the model instead of a flip book? like actually make the model do it and such".

- **Decision.** While a fired card's film plays, the team's other animals are hidden with their bars, and shown again
  when it ends. The close-ups and the presses' side shot keep them in view as above. The foes stay; one in front of
  the shot fades.
- **Decision.** A book may name a `stage`: an animal whose baked clips (decision 0133) hold a clip of that name
  performs it over the battle in place of the sheets, at the book's own timing, so the server is unchanged. The
  client moves the model along `PowerFlipbooks.travel` (it charges faster and faster, leaps onto the foes the card
  hits, lands on the impact, holds, hops home) and puts it back where the server has it. The camera watches from the
  battle's +Z side, level, the ground 72 % of the way down like a film's feet, and shakes on its blows. Its effects are
  the spell `<asset>@<stage>` in the Spells modules. An animal without the clip plays the sheets.
- **Decision.** Caldera Crash is the first: the clip `power_caldera` (`rigs/clipsets/rhino.py`), 6 s with the crash at
  82/24 s, exported with `CLIPS_ONLY=1`, so the model, its texture and its upload are unchanged.
- **Fact** (Studio, 2026-12-07, local build `dev`): the Rhino charged 39 studs, leapt 11 studs high, came down by the
  Shadow Archer it struck at 3.4 s, and stood on its home spot again, to the stud, when the film ended; at x2 the clip
  ended in 3.1 s; mid-film both a staged and a flipbook film had the teammates hidden with their bars off, and both
  showed them again after; no script errors.
- **Fact** (`clips.py` measure): the clip's worst squash is 10.7 % of the skin (at the crash), against 10.9 % in
  `run_charge` and 17.2 % in `fall_topple`, both already in the game; its worst stretch is 7.4 % (the rear).
- **Assumption.** The client may move the attacker while a book plays: the server's card event only waits then, and
  nothing else in the battle moves it.

## Amendment, 2026-12-07: all nine films performed by the models (STATION-272, STATION-273)

SHANNON, 2026-12-07, after Caldera Crash: "thats fantastic dude can we do that for all three of the new power
animations on these three guys?", and while it was built: "be careful that the attacks dont get too close to the
enemies when they rush at them".

- **Decision.** Every book of the Lava Rhino, Sun Lion and Phoenix Flamingo names a `stage`. A stage is data in
  `PowerFlipbooks.STAGES`: its clip, its path as keys (`t`, `along`, `up`, `arc`, `ease`), its camera shots (`home`,
  `wide`, `land`) and its shakes. Caldera Crash keeps its path, shots and shakes, now as data.
- **Decision.** The ★ and ★★★ films are new clips keyed to their books (Cinder Gore, Solar Pounce, Sunfall, Flame
  Quills, Rebirth; Caldera Crash before them), each with its spell `<asset>@<stage>`. The ★★ films (Magma Eruption,
  Solar Flare, Firebird) replay the animal's own `magic` clip and spell, slowed (`own`, its hit's second) so its hit
  lands on the book's impact, then at its own pace.
- **Decision.** A rushing animal stops `reach` of its lengths short of the near side of the foes it hits, whatever
  their size, and every rushing stage's reach is over half its length (0.65, Rebirth 0.7), so its front stops clear
  of them; the spec checks it. The wide shot holds it and the foes; the landing shot holds it and the foes it struck,
  and fades a foe in front of either.
- **Decision.** The animal card (`HudHover`) stays shut while a model performs (`R.staging`), as the model runs under
  the mouse.
- **Fact** (Studio, 2026-12-07, local build `dev`, each film by a Studio-only hook on the second foe): all nine played
  on the models and ended with the animal on its home spot to the stud; at the hit the gap from the attacker's front
  to the struck foe's near side was 3.2 studs (Cinder Gore, Caldera Crash), 2.4 (Solar Pounce, Sunfall) and 2.0
  (Rebirth); the ★★ clips were at their own hit when the book was at its impact; at x2 Rebirth ended in 2.95 s; after
  the films no model was faded or posed and the card hold was off; no script errors.
- **Fact** (`measure.py`): the new clips' worst stretch is 8.2 % (Sunfall) and 7.7 % (Solar Pounce), against 7.7 % in
  the lion's own landing; the flamingo's trailing legs keep its thigh under a half turn, which the export's packed
  turns cannot hold.

## Amendment, 2026-12-07: three more animals, performed by their models with no films (STATION-276)

SHANNON, 2026-12-07: "can you do what you did for the last three models for three more? make them three levels of
power attacks and make their actual model do it". SHANNON named no animals. Claude took one of each role whose mythic
model is in the game: the Pharaoh Jackal (attack), the Island Tortoise (defence) and the Black Hole Meerkat (utility).

- **Decision.** Their nine books are `staged(stars, title, stage)`: the standard timing of their stars (48, 84 and 144
  frames at 24 fps, the hit on frame 19, 34 and 82) and no sheets. No film was rendered or uploaded for them: only the
  model performs the attack. `Flipbook.play` returns at once for a book with no sheets.
- **Decision.** As before, ★ and ★★★ are new clips keyed to the books, each with its spell `<asset>@<stage>`, and ★★
  replays the animal's own `magic` clip and spell, slowed so its hit lands on the book's impact:
  - Pharaoh Jackal: Tomb Fang (leaps and bites as golden jaws snap shut on the foe), Judgement of Anubis, Pharaoh's
    Hunt (howls up a spirit pack that runs beside it, and crashes on the foes as a golden pyramid falls on them).
  - Island Tortoise: Reef Ram (charges behind a bow wave), Island Surge, Tidal Breaker (stamps up a wave, rides it shut
    in its shell and is thrown onto the foes).
  - Black Hole Meerkat: Dark Star (throws a small black hole from home), Singularity, Event Horizon (curls into a dark
    sphere, rises over the foes and drops on them as a black hole).
- **Decision.** Two additions to the spell kit: `kit:ghost` with no pose copies the animal's own pose each frame (the
  spirit pack), and `Spells.streak` keeps a trail behind something that moves.
- **Decision.** A second test team, `pharaohs` (`WaveShow.team`: these three and the Frost Elephant as Titan). The
  admin's picker has a Team button (mine, `mythics`, `pharaohs`); `rumble_start`'s item list carries the team's name.
- **Fact** (Studio, 2026-12-07, local build `52725c0`): all nine played on the models through a Studio-only driver
  that mirrors `perform()`, were looked at on stills at their key moments, and ended with the animal on its home spot
  to the stud and unturned; Judgement of Anubis was also played as a real card in a real turn (its title up, 3.48 s
  for a 3.5 s book, 876 to the Shadow Knight); the picker's Team button fielded the Pharaoh team; no script errors.
- **Fact** (computed from the stages' reach and the Hit sizes read in Studio, not measured at the hit): the attacker's
  front stops 1.1 studs (jackal), 2.2 (tortoise) and 1.0 (meerkat) short of the near side of the foes it rushes.
- **Fact** (skin measured every 0.1 s, share of the skin changed in length): Pharaoh's Hunt 16.4 % and Tomb Fang
  12.8 %, against 24.5 % in the jackal's `fall_slump`; Event Horizon 17.6 % and Dark Star 7.0 %, against 20.5 % in the
  meerkat's `fall_sit`. The tortoise's legs fold no further than they do: beyond that a thigh nears the half turn the
  export's packed turns cannot hold (`export_game.py`'s self-check refused it).
- **Decision** (SHANNON, 2026-12-07, on seeing the attacks: "his legs in general are twisted, fixing that should fix
  it in the attack as well"). The Island Tortoise's legs were wrung in every clip: standing as made, the IK had turned
  each foreleg 107 degrees and each hind leg 68 degrees about its own length, between a shell and a foot that did not
  turn. Its stumps are made all but straight and bend, as far as they bend, out to the side, while the rig's knee
  poles stand before and behind the legs; the IK rolled each leg to face its pole. `rigpose.Rig.untwist` now stands
  such a leg's pole where the leg was made to bend and sets the pole angle that leaves the leg as made (0.04 degrees
  left). It acts only on a leg turned 45 degrees or more, so every other animal's clips bake as before. The model and
  its bones are unchanged: all nine of the tortoise's clips were baked again, nothing was uploaded.
- **Fact** (Studio, 2026-12-07): standing and walking, its legs are the straight stumps of its model, toes forward;
  shut in its shell on the wave they fold out to its sides. Skin changed at worst, now measured against the model as
  made: Tidal Breaker 22.4 % and Reef Ram 22.0 %, against 18.6 % in the tortoise's own `hit_tuck`.
- **Fact** (the same measure on the other rigs): the hind legs of the plain, Mesa and Woodland tortoises are turned
  75 to 77 degrees in the same way (their forelegs 11 to 13). Their clips were not baked again here.

## Amendment, 2026-12-07: the Thunder Cheetah, Crystal Rhino and Diamond Giraffe (STATION-277)

SHANNON, 2026-12-07: "ok after this can you do it for the next three animals, and then if im not here when youre done
with those 3 move onto the next 3". SHANNON named no animals. Claude took one of each role again, each of a species not
yet done: the Thunder Cheetah (attack), the Crystal Rhino (defence) and the Diamond Giraffe (utility). An elephant
cannot be one: a Titan takes no card (`RumbleRules.fits`).

- **Decision.** Nine more `staged()` books with no sheets, as STATION-276's; ★ and ★★★ are new clips keyed to the
  books, each with its spell `<asset>@<stage>`, and ★★ replays the animal's own `magic` clip and spell:
  - Thunder Cheetah: Thunder Rake (a flat dash in a streak of storm light, three claw marks torn down through the foe
    as a bolt falls on it), Thunderhead, Stormbreak (its thunderhead strikes it; it sprints leaving two of itself
    behind while the cloud races ahead to hang over the foes; it leaps, and the storm breaks on them bolt after bolt).
  - Crystal Rhino: Crystal Spires (it stays home: rears and stamps, and spires of crystal in the seven colours break
    out of the ground one after another all the way to the foe), Prism Beam, Shatterhorn (a lance of crystal grows on
    its horn as it grinds it on the ground; one long charge, crystals breaking out at its heels; it hooks its horn up
    and the lance shatters through the foes as a crown of crystal bursts out under them).
  - Diamond Giraffe: Diamond Lash (it stays home: its neck winds out and whips shards of diamond off its horns in a
    fan), Diamond Prison, Brilliant Cut (a great diamond forms high over the foes while its head is at the sky; it
    gallops up, rears to its full height, and the diamond falls point first on its horns' stroke).
- **Decision.** Two of the ★★★ do not leap, so they keep paths of their own and not `CRASH`: the rhino charges the
  whole way and is still gathering speed at the hit; the giraffe gallops up, stops and rears where it stands. The
  giraffe goes home on a low hop (`arc = 0.2`): an arc is in its heights, and it is 24 studs tall. Its `reach` is 0.8,
  as its neck comes down in front of it.
- **Decision.** A third test team, `storms` (`WaveShow.team`: these three and the Frost Elephant as Titan), on the
  picker's Team button after `pharaohs`.
- **Fact** (Studio, 2026-12-07, local build `52725c0` with these modules synced): all nine played on the models
  through the Studio-only driver that mirrors `perform()`, with its shots and shakes, were looked at on recordings
  frame by frame, and ended with the animal put back on its home spot; no script errors. None was played as a real
  card in a real turn.
- **Fact** (computed from the stages' reach and the models' lengths of 13.5, 18.4 and 25.2 studs, not measured at the
  hit): the attacker's front stops 2.0 studs (cheetah) and 2.8 (rhino) short of the near side of the foes it rushes;
  the giraffe's 7.6, and on the recording its lowered head ends a few studs short of the nearest foe.
- **Fact** (skin measured every 0.05 s, share of the skin changed in length): Stormbreak 20.4 % and Thunder Rake
  17.9 %, against 19.4 % in the cheetah's own idle (`idle_blocks`) and 20.3 % in `win_stretch`; Shatterhorn 9.4 % and
  Crystal Spires 9.7 %, against 9.4 % in the rhino's `power_prism`; Brilliant Cut 8.5 % and Diamond Lash 1.2 %,
  against 4.7 % in the giraffe's walk and 41.0 % in its `fall_fold`.
- **Fact.** The seven earlier clips of each of the three modules are unchanged (the export added lines and removed
  none); no model, texture or upload changed.

## Amendment, 2026-12-07: the Odin Jackal, Woodland Tortoise and Frost Phoenix Flamingo (STATION-278)

The same request of SHANNON's (STATION-277: "...and then if im not here when youre done with those 3 move onto the
next 3"). SHANNON was not there and named no animals. Claude took one of each role: the Odin Jackal (attack), the
Woodland Tortoise (defence) and the Frost Phoenix Flamingo (utility), each a second animal of a species already done,
so each reuses its family's clip set and spell file.

- **Decision.** Nine more `staged()` books with no sheets; ★ and ★★★ are new clips keyed to the books, each with its
  spell `<asset>@<stage>`, and ★★ replays the animal's own `magic` clip and spell:
  - Odin Jackal: Gungnir (it stays home: a spear of light forms over its back in a ring of runes, it rocks back and
    snaps its head forward, and the spear flies through the foe; it howls), Ravens, Ragnarok (it paws a rune circle
    into the earth and howls; two ravens wheel over it and fly beside it as it gallops; the spear forms over the foes
    and falls into them as it lands, with lightning off it to the ground; it howls again and hops home).
  - Woodland Tortoise: Acorn Volley (it stays home: shakes the trees on its shell, bucks, and five acorns fly in an
    arc onto the foe, where sprouts and toadstools come up), Sprouting Grove, Great Oak (it sets a seed in the earth
    with its nose and marches, sprouts coming up in its steps; roots crack the ground under the foes; it rears and
    stamps, and an oak bursts up through them; it looks up at it, shuts itself in its shell and spins home).
  - Frost Phoenix Flamingo: Frost Crescent (it stays home: a pirouette in a whirl of snow, and its kick sends a
    crescent of frost along the ground that locks the foe in ice, which then breaks), Frozen Pyre, Absolute Zero (wings
    of ice open on its back; it flies low and fast, ice growing in its wake, brakes over the foes and stabs down with
    its beak; a glacier closes on them, it bows, the glacier shatters, and it hops home).
- **Decision.** The tortoise and the flamingo keep paths of their own for ★★★, not `CRASH`: the tortoise marches up
  and does not leap (as STATION-277's rhino), and goes home spinning in its shell; the flamingo flies at 0.45 of its
  height and drops onto the hit. Both stop at `reach` 0.8, the jackal at `CRASH`'s way with 0.65.
- **Decision.** Two poses of the families' sets did not fit these two rigs and got one of their own, measured before
  any clip used them. The tortoise's `SHELL` (the Island Tortoise's shut shell) changed 28.8 % of the Woodland
  Tortoise's skin standing still; `SHUT` (its `TUCK` with the head pulled in) changes 17.7 %, the same as its own
  `fall_shut`. The flamingo's `FLY` turned the Frost Phoenix's thigh 178 degrees (the export refuses a half turn) and
  changed 15.6 to 20 % of its skin; `GLIDE` trails the legs less.
- **Decision.** The Woodland Tortoise's hind legs were turned 75.9 degrees by the IK (STATION-276's finding);
  `rigpose.Rig.untwist` now straightens them (0.11 degrees), so all nine of its clips were baked again and its seven
  earlier ones changed with them. The plain and Mesa tortoises' hind legs are still turned and their clips are not
  baked again.
- **Decision.** A fourth test team, `ravens` (`WaveShow.team`: these three and the Frost Elephant as Titan), on the
  picker's Team button after `storms`.
- **Fact** (Studio, 2026-12-07, local build `52725c0` with these modules synced): all nine played on the models
  through the Studio-only driver that mirrors `perform()`, with its shots and shakes, were recorded twice and looked
  at frame by frame, and ended with the animal put back on its home spot; no script errors. None was played as a real
  card in a real turn. After the first recording: the spear and the ravens were drawn larger (their sizes went by the
  animal's `k`, which is 1 for a jackal; the spear's now go by its length), the spear hangs lower, the lightning is
  fewer and thinner bolts, the oak is shorter and stays until the tortoise turns for home, the whirl of snow no longer
  hides the bird, the ice wings sit on its back and not on its wing anchors (which are under it), and three effects
  that follow the animal on its way (the ravens, the sprouts in the tortoise's steps, the ice in the flamingo's wake)
  go by its `back` anchor: `f.mid` is where the cast began, not where the animal is.
- **Fact** (seen on the recordings, not changed): a jackal is 7.4 studs long, so `perform()`'s wide shot, whose width
  goes by the animal's length, puts the foes at its right edge and cuts part of Gungnir's hit off.
- **Fact** (computed from the stages' reach and the models' lengths of 7.4, 14.8 and 9.9 studs, not measured at the
  hit): the attacker's front stops 1.1 studs (jackal), 4.4 (tortoise) and 3.0 (flamingo) short of the near side of the
  foes it rushes.
- **Fact** (skin measured every 0.05 s, share of the skin changed in length): Gungnir 17.8 % and Ragnarok 18.0 %,
  against 16.7 % in the Odin Jackal's `power_howl` and 18.5 % in its `fall_roll`; Acorn Volley 8.7 % and Great Oak
  20.7 %, against 16.3 % in the Woodland Tortoise's `power_bulwark` and 17.7 % in its `fall_shut` (all with the
  straightened legs); Frost Crescent 7.7 % and Absolute Zero 10.5 %, against 10.2 % in the Frost Phoenix's
  `fall_topple`.
- **Fact.** The seven earlier clips of the Odin Jackal's and the Frost Phoenix Flamingo's modules are unchanged (the
  export added lines and removed none); no model, texture or upload changed.

## Amendment, 2026-12-08: every animal left with baked clips (STATION-279)

SHANNON, after STATION-278's three: "ok now do this for the rest of the animals".

- **Decision.** "The rest" is every animal that has a baked clip module and no staged books yet, 21 of them: the
  Cheetah, Lightning Cheetah and Hurricane Cheetah; the Lion, Moon Lion and Shadow Lion; the Flamingo, King Flamingo
  and Thunderbird Flamingo; the Giraffe, Acacia Giraffe and Amber Giraffe; the Meerkat, Alien Meerkat and Comet
  Meerkat; the Jackal and Zeus Jackal; the Rhino and Earth Rhino; the Tortoise and Mesa Tortoise. With the twelve
  before them that is 99 books with a stage. Left out: the elephants (Titans take no card), and the animals with no
  baked clip module, which are posed the old way (the retired Sphinx Jackal and Gemshell Tortoise; the Eternals, the
  Sahara Guardian, Molten Sun Rhino and Sunfire War-Tortoise). Those would need a rig and an upload first, and
  nothing is uploaded until SHANNON says go.
- **Decision.** As in STATION-276 to 278: ★ and ★★★ are new clips keyed to the books (42 of them), each with its
  spell `<asset>@<stage>`, ★★ replays the animal's own `magic` clip and spell, and no film is made:
  - Cheetah: Sky Pounce (it coils, goes up and over on a streak of wind and comes down forepaws first, tearing a
    cross through the foe), Wind Blades, Gale Rush (the wind gathers round it as it settles into the blocks; it
    sprints trailing lines of it, leaps with a blade of wind on each forepaw and crosses them through the foes).
  - Lightning Cheetah: Zigzag Bolt (its dash is a bolt along the ground, one of itself left behind it; its jaws shut
    on the foe and the charge jumps to either side), Chain Lightning, Lightspeed (its tail cracks a charge down on
    its own back; it sprints as a bolt with two of itself behind it, leaps, and its tail cracks forward: one bolt
    through all the foes, which chains on round them).
  - Hurricane Cheetah: Twister Tail (it stays home: its tail stirs a twister out of the air and cracks it off along
    the ground to the foe, where it turns and unravels), Eye of the Storm, Landfall (its whirl raises a cyclone
    round it; it sprints in the eye of it, and its leap throws the cyclone onto the foes, where it rages and blows
    itself out).
  - Lion: Claw Rush (it bounds in, gold on its forepaw, and three claws of gold light rake down through the foe),
    Golden Roar, Royal Maul (its claws strike sparks from the ground and stay alight; it gallops, leaps and crashes
    down on the foes, and each swipe after rakes three claws of gold through them; it roars).
  - Moon Lion: Crescent Claw (it stays home: its swipe throws a crescent of moonlight that grows on its way and
    bursts on the foe), Moonfall, Lunar Eclipse (a full moon rises over the foes as it bows; its roar draws a shadow
    across it and it gallops under the black moon's ring; as it crashes down the ring bursts and the light falls on
    them in a pillar).
  - Shadow Lion: Night Fang (it goes across the ground with a pool of shadow, dark as its shadow, and fangs of shadow
    snap shut under the foe as it bites), Shadow Claws, Pride of Shadows (two lions of shadow rise out of its shadow
    beside it; all three gallop and leap together, and the shadows go on through the foes as it crashes down).
  - Flamingo: Stilt Kick (it sprints in trailing pink, and its kick lands in a crescent of pink light and a puff of
    feathers), Feather Darts, Flamboyance (its call brings a flock of pink flamingos that falls in behind it as it
    takes off; they fly as one and dive, each landing in a burst of feathers).
  - King Flamingo: Crown Strike (it prances in; a crown of light forms over the foe, and its beak drives the crown
    down onto it), Royal Fan, Coronation (a great fan of light opens behind it, an eye on every ray; a crown as wide
    as the foes forms over them while it runs, and falls on them under its stomp in a pillar of gold).
  - Thunderbird Flamingo: Thunder Call (it stays home: a thundercloud gathers over the foe, it throws its head up
    and calls, and the bolt comes down), Storm Stomp, Skybreaker (each stomp sends lightning out along the ground as
    a storm gathers over it; it springs up into the cloud and comes down on the foes with the bolt behind it).
  - Giraffe: Sky Kick (it gallops in and chops its hoof down in a crescent of light that goes through the foe as a
    short lance), Sky Lance, Rain of Lances (a great lance forms over the foes, six more in a ring round it; the
    great one falls on its stroke, and the six rain after it).
  - Acacia Giraffe: Thorn Lash (it stays home: a thorny vine grows off its horns, and the crack of its neck throws
    it out to the foe), Thorn Grove, Great Acacia (its stamp sends roots running ahead of its gallop; on its second
    stamp a great acacia breaks out of the ground under the foes, and goes back to leaves).
  - Amber Giraffe: Amber Hammer (a block of amber sets round its horns as it gallops in, and breaks on the foe),
    Amber Burst, Amber Scythe (resin sets into a blade on its lowered horns; its stroke goes across the foes as a
    great blade of light, amber breaking out of the ground in its wake).
  - Meerkat: Quick Claw (it dashes in and rakes three lines of light down across the foe), Sun Orb, Burrow Blitz (it
    digs and goes down its hole; a mound runs under the ground to the foes, and it bursts out in front of them, a
    little sun gathering on its fists, and brings it down on them).
  - Alien Meerkat: Ray Blast (it stays home: a charge builds between its paws and it fires it as a ray, rings left
    hanging along it), Abduction Beam, Mothership (its saucer comes at its bark, takes it up in its beam, carries it
    over the foes and lets it go; as it lands on them the saucer fires straight down, and is gone).
  - Comet Meerkat: Comet Dash (it dashes in with a comet's tail behind it, and fangs of starlight close on the foe),
    Comet Strike, Shooting Star (it points at the sky, springs up and becomes the comet, and falls on the foes; stars
    are thrown up out of the crater).
  - Jackal: Snap Bite (it runs in, and jaws of pale light snap shut on the foe with its bite, and once more, smaller,
    with its second), Spirit Pack, Pack Ambush (it finds the scent and howls; its pack answers from where it lies up
    round the foes, a spirit flame each with eyes in it; as it gallops in three spirit jackals spring on the foes one
    after another, the last as it lands on them itself; it howls).
  - Zeus Jackal: Storm Fang (lightning runs over its back; it springs in a streak of it, and as it bites it earths
    through its jaws into the ground), Thunderbolt, Wrath of Olympus (its storm gathers over it as it rears, and the
    thunder answers its stamp; the storm rides over it on the gallop, striking the ground at its heels; as it lands
    the sky falls on the foes in three bolts; it howls).
  - Rhino: Shoulder Charge (it charges and turns its shoulder in, and the blow goes through the foe in a wave), Horn
    Lance, Stampede (each stamp rings the ground, and its bellow calls up three rhinos of amber light that charge the
    whole way with it in its own stride and run on through the foes as its horn hooks up through them).
  - Earth Rhino: Upheaval (it charges with its horn in the ground, and its heave brings the ground up under the foe
    in a fan of rock), Fault Line, Earthsplitter (each heave of its horn brings rocks up out of the ground round it;
    they hang over it on the charge and are thrown at the foes as it leaps; where it lands the ground splits under
    them, a glowing crack along the battle).
  - Tortoise: Spin Dash (its runes wind it up; it skates in on its plate, spinning, the rim of its shell a ring of
    jade light, and skates home), Shell Nova, Jade Cannonball (its runes wind it up while a second circle opens under
    the foes; it is shot off and comes over the field as a comet of jade, and where it lands its nova goes off).
  - Mesa Tortoise: Boulder Roll (it stays home: its stamp brings a boulder of red rock up before it, and it rams it
    off down the field onto the foe), Rising Butte, Landslide (its butte comes up under it and lifts it over the
    field; the butte's side gives way as it shuts itself in, and it rides the slope down onto the foes; butte and
    slope sink back into the ground).
- **Decision.** The paths stages share are named in `PowerFlipbooks`. `CRASH` (STATION-277) carries the ★★★ of the
  three cheetahs, the three lions, the King Flamingo, the two jackals and the Earth Rhino. `SOAR` is the Phoenix
  Flamingo's `rebirth` (it rises over home and dives), now the Thunderbird Flamingo's and the Comet Meerkat's too.
  `REAR` is the Diamond Giraffe's `cut` (it gallops up and rears, with no leap), now all three giraffes'. `CHARGE` is
  the Crystal Rhino's `shatterhorn` (it charges the whole way), now the Rhino's Stampede too. `strike` takes the arc
  of the hop home (`back`: 0.2 for a giraffe, none for the Tortoise, which skates). Five ★★★ keep a path of their
  own: the Flamingo flies with its flock at 1.3 of its height and dives; the Meerkat goes 1.4 of its height under the
  ground and comes up before the foes; the Alien Meerkat's saucer carries it as the Black Hole Meerkat's hole does,
  but only 1.1 of its height up, where the saucer stays in the shot; the Tortoise is shot from home in one arc 3.2 of
  its height high; the Mesa Tortoise is lifted 1.5 of its height on its spot and slides down. Six ★ are cast from
  home (Twister Tail, Crescent Claw, Thunder Call, Thorn Lash, Ray Blast, Boulder Roll). The rushing stages stop 0.6
  to 0.8 of the animal's length short of the foes.
- **Decision.** `perform()`'s wide shot keeps no less than 14 studs to spare beside the way; it kept 2.6 of the
  animal's lengths, and a meerkat is 3 to 5 studs long, so the foes stood at the picture's edge. Longer animals'
  shots are unchanged (a 7.4 stud jackal's 2.6 lengths are 19 studs).
- **Decision.** What the staged spells share is in `Spells/init.luau`: `Spells.own` (a cast's own state: where it
  began, its prints and trails), `prints` (lit pawprints), `after` (copies of itself left behind it) and `hit` (the
  star, ring, sparks and light of a hit). Two findings about
  `Kit.ghost`, the see-through copy of the animal: a copy stands where the animal did when the copy was first drawn,
  so one that must stand somewhere on the field (the Jackal's spirit pack) is drawn from the cast's start, while the
  animal is still home; and a copy once drawn at alpha 0 stayed unseen for good (its loop leaves a part at
  Transparency 1 alone), so its alpha no longer goes below 0.001.
- **Decision.** Clip sets share keys where a new clip repeats an older animal's: the giraffes' `_charge` (the
  Diamond Giraffe's gallop up), the meerkats' `HORIZON_KEYS`, the jackals' `_chase`, the rhinos' `_charged`,
  `_bellow` and `_burst`, the tortoises' `_onward`. The Diamond Giraffe's, Black Hole Meerkat's, Pharaoh and Odin
  Jackals' and Lava and Crystal Rhinos' modules, baked again from the changed sets, are byte-identical to the game's.
- **Decision.** The plain and Mesa tortoises' hind legs were wrung 74.9 and 77.0 degrees at rest, as the Woodland
  Tortoise's were (STATION-278 left them). `untwist` straightens every leg it bakes, so their new clips could only be
  baked straight, and a straight clip beside a wrung one would pop: all nine clips of both modules are baked again
  (heights 4.907 and 8.856 and the headers unchanged). The Island Tortoise's `SHELL` pose changed 34.7 % and 31.8 %
  of their skin standing still, so both spin with their legs tucked (`SHUT`: 22.4 % and 16.2 %).
- **Decision.** Seven more test teams (`WaveShow.team`, on the picker's Team button after `ravens`): `cheetahs`,
  `lions`, `flamingos`, `giraffes` and `meerkats` (a family's three each), `jackals` (Jackal, Zeus Jackal, Rhino) and
  `tortoises` (Tortoise, Mesa Tortoise, Earth Rhino), each with the Frost Elephant as Titan. `WaveShow.asked` finds
  the team an item list names; the server no longer lists the names itself.
- **Fact** (Studio, 2026-12-08, local build `52725c0` with these modules synced): all 63 played on the models
  through the Studio-only driver that mirrors `perform()`, with its shots and shakes, were recorded at least twice
  and looked at frame by frame, and ended with the animal put back on its home spot; no script errors. Then all
  eleven test teams, the four earlier ones too, were played once more from the final code (99 films) with no script
  error; those last plays were not looked at frame by frame. None was played as a real card in a real turn. The two
  re-baked tortoises' idle stance was looked at from behind in the battle (hind legs straight); their walk, fall, win
  and ranch idle were not looked at.
- **Fact** (changed after a first recording): props and copies of the animal on the camera's side of a close shot
  fill it, so they stand on the far side (`Spells.near`, asked from home: from the foes the opening shot's camera is
  back down the field, on neither side); a flat ring is edge-on to the side shot, so it is tipped toward the camera;
  sizes go by the animal's length or height, not its `k`; what stands high over home or the foes falls out of the
  close shots (the saucer sits just over the meerkat's head); dark rock before the dark castle and brown on the
  brown ground are lost without a lit core. The Jackal's spirit pack stood beyond the foes, outside the shot, and
  was never drawn (the two findings above); the Rhino's herd, a length apart now, was one blur; the Zeus Jackal's
  three bolts hid the foes and are thinner.
- **Fact** (skin measured every 0.05 s, share of the skin changed in length; in brackets the worst of the animal's
  own earlier clips named):
  Cheetah Sky Pounce 29.3 and Gale Rush 28.7 (its attack_dash 28.0); Lightning Cheetah Zigzag Bolt 15.3 and
  Lightspeed 17.6 (power_tailbolt 16.5); Hurricane Cheetah Twister Tail 12.9 and Landfall 16.9 (attack_sweep 19.8);
  Lion Claw Rush 10.9 and Royal Maul 13.3 (win_roar 14.3); Moon Lion Crescent Claw 23.5 and Lunar Eclipse 23.7
  (fall_slump 28.4); Shadow Lion Night Fang 13.4 and Pride of Shadows 14.2 (power_claws 15.5); Flamingo Stilt Kick
  5.2 and Flamboyance 10.5 at one frame (fall_fold 8.0); King Flamingo Crown Strike 1.9 and Coronation 3.1
  (fall_topple 3.3); Thunderbird Flamingo Thunder Call 3.4 and Skybreaker 4.8 (power_stomp 5.0); Giraffe Sky Kick
  7.7 and Rain of Lances 9.0 (attack_kick 7.7, fall_topple 13.9); Acacia Giraffe Thorn Lash 2.3 and Great Acacia 3.7
  (fall_fold 16.0); Amber Giraffe Amber Hammer 4.5 and Amber Scythe 6.0 (power_stampede 6.5); Meerkat Quick Claw
  13.2 and Burrow Blitz 17.7 while curled under the ground, unseen (power_dig 14.3); Alien Meerkat Ray Blast 11.8
  and Mothership 17.1 (power_call 8.4, fall_sit 21.1); Comet Meerkat Comet Dash 11.3 and Shooting Star 11.5
  (power_slam 14.7); Jackal Snap Bite 11.7 and Pack Ambush 16.3 (power_howl 15.0, win_howl 21.7); Zeus Jackal Storm
  Fang 18.6 and Wrath of Olympus 23.3 in the gallop (power_pounce 25.9, fall_slump 31.4); Rhino Shoulder Charge 14.4
  and Stampede 11.0 (fall_topple 16.2); Earth Rhino Upheaval 17.6 and Earthsplitter 17.5 (fall_topple 20.9);
  Tortoise Spin Dash 27.1 and Jade Cannonball 27.1, both while shut and spinning (power_nova 25.4, the shut pose
  alone 22.4); Mesa Tortoise Boulder Roll 10.2 and Landslide 20.7 (win_twirl 20.6).
- **Fact.** The twelve earlier animals' clip modules are unchanged. Nineteen of the 21 modules gained two clips (256
  lines) and lost no line; the two tortoises' were written whole. No model, texture or upload changed.
