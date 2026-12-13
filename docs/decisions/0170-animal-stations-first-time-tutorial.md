# 0170: Animal Stations: the new intro and first-time tutorial

Date: 2026-12-13. Status: accepted (the owner reviewed the plan on the Workboard: "the plan looks good so far", "do
everything you think would make it better"); not yet run in Studio. Task: STATION-299. Replaces the draft of pull
request #164 (STATION-294).

## The rules

- A new player cannot skip it. A player who leaves comes back to the step they left (`intro`, `tour` in the save).
- One battle with the Professor's four that cannot be lost, then the walk through the ranch. A finished player may
  replay the Professor and his battle from the Sound panel, may leave it, and gets nothing for it.
- The server decides every grant, price and step. Coins: the battle pays 300 (three eggs at 100), the Professor gives
  400 for the Hatchery's first level (400), the end pays 300. A new player ends with three animals (Attack, Defence,
  Utility; one rare or better, hatched last or before), 300 coins, nine power cards, a fourth nest and a trained level.
- Short of coins in the tutorial (egg or Hatchery), the Professor covers the rest.
- Every step passes by tap, click, keys and gamepad: a doing step shows "Help me" after 30 s (at once with a gamepad),
  and the server lets a player past a step they have been at for 60 s. A lesson of the battle holds at most 120 s. A
  battle refused for 30 s (no free arena) counts as won.
- Saves from before it that had finished or skipped the old intro are finished (`tour` 0).

## The script, in order

| # | What the player sees | Words |
| --- | --- | --- |
| 1 | Loading cover: "Jungle Rumble!", a moving bar, the story, then Begin | "Waking the jungle..." / "Feeding the animals..." / "Building your ranch..." / "The Shadow Legion has taken the old castle. One ranch at a time, the jungle is taking it back. Yours is next." |
| 2 | The camera glides to the castle; the Professor's two bubbles (dot 1) | "I'm the Professor. See that castle? The Shadow Legion holds it, and their knights are marching on the ranches." / "They are strong, but slow. Animals that fight together can beat them. You have none yet, so borrow mine!" |
| 3 | One battle, two Shadow Knights (dot 2) | "Your turn! Every animal needs a move." / TAP, STOP, COMBO, MASH / "The Legion hits back! DODGE..." / "New: power cards!" / "A ★ card costs 2 stamina." / "Every press that is not a Miss adds 1 to your chain. This card fires at 3." |
| 4 | Back at the ranch (dot 3) | "Well fought! The Legion dropped 300 coins and 9 power cards. Now let's get you animals of your own." |
| 5 | Buy three Meadow Eggs; they go into the nests | "Eggs are how animals join you. Buy three Meadow Eggs." |
| 6 | A gold line to each nest (dot 4) | "Your eggs are in the nests. Follow the gold line and open them." Each hatch: "Zuri joined. Attack hits hard." |
| 7 | The team card with the three faces | "This is your team!" |
| 8 | Train one; the first level lands in 20 s (dot 5) | "Training makes an animal stronger, even while you are away. Open Animals, pick one and press Train." |
| 9 | While it cooks, the menus one at a time: War Map, Animals, Eggs, Ranch, goal strip (dot 6) | one line each |
| 10 | Stop the training (dot 7) | "New level! Open Animals and press Stop to bring your animal back." |
| 11 | Upgrade the Hatchery, then the camera shows the new nest (dot 8) | "Here are 400 coins from me..." / "A fourth nest!" |
| 12 | The War Map on Region 1 (dot 9) | "You are ready! Win Region 1's battles for coins, XP and stars. Beat its boss for 3 new power cards." Start Region 1 or Finish |

Words are in `LoadCover.client.luau`, `HudIntro.luau` (`BUBBLES`, `WORDS`, `SAYS`, `STEP`) and `HudTour.luau`
(`WORDS`, `MENUS`).

## Changed

- Removed: the classic three show battles (`StationIntro.FIGHTS`, their lessons), the two other scripted battles, the
  eggs given free and hatched one after another. With `RUMBLE_OPEN` false the intro's battle is still a Rumble one.
- Funnel steps: "Intro battle started", "Intro battle won", "Starter eggs bought", "First animal", "Intro done".
  `IntroSkipped` is no longer logged.
- Lessons of the old battles 2 and 3 that are gone: stars, wasted card, heavier moves, stamina, Guard, RUMBLE!. A new
  player meets those in the campaign, untaught.

## Reasoned, not run

Only the pure rules have specs. Not seen on a screen: the cover, the castle shot, every card's fit (desktop and phone),
the gold line, the rings, the nest shot, gamepad and touch, a rejoin at each step, a refused battle.
