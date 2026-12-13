# 0170: Animal Stations: the first-time tutorial (first draft)

Date: 2026-12-13. Status: draft for SHANNON's review; not yet run in Studio. Task: STATION-294.

## Why

SHANNON: "draft up a comprehensive unskippable introduction to the game, a loading screen and an intro card and a
tutorial that covers everything you need to know to start, walking you through core mechanics and doing the professors
tutorial battles before walking you to your eggs to hatch your starter team that guarantees one of each class."

## The rules

- A player who has not finished cannot skip: there is no button, and the server refuses `skip` (`first_time`).
- A player who has finished may replay it from the Sound panel ("Replay the intro") and may leave the replay. A replay
  gives nothing and has no egg walk. A save that finished or skipped the old intro is finished. The replay's button
  reads "Leave replay", then "SURE?"; after its goodbye a message says "A replay: the eggs, the coins and the cards
  were given the first time".
- The save holds two booleans: `intro` (the three battles are won) and `tour` (the walk and the ranch tour are still
  due). Leaving and rejoining: before the third battle is won, the welcome and battle 1 again (nothing was paid, so
  nothing is paid twice); after it, the walk, or the ranch tour from its first card once no starter egg is left.
- No step may wait for ever:

| What can go wrong | What happens |
| --- | --- |
| A battle is refused (every arena taken, an error) | The card stays with the reason. A press 30 s or more after the first refusal counts the battle as won. |
| A lesson of a classic battle is not done | The fight goes on after 30 s. |
| A lesson of a Rumble battle is not got past | Every control comes back after 120 s on that one lesson. |
| The starter eggs cannot be opened (full barn, stored eggs) | The walk is passed over. |
| The player cannot reach the nests, or a nest is missing | "Hatch from here" (after 20 s, or 4 s with no nest found). |
| The character is reset | The goodbye's button keeps asking to go home for 8 s; the gold line moves to the new character. |
| The loading cover's things never come | It lifts after 20 s (unchanged). |

The order and the skip rule are pure functions in `StationIntro` (`step`, `mayLeave`, `starterEgg`, `endTour`,
`passOver`, `TOUR`), with specs in `tests/StationIntro.spec.luau`.

## The script, in order

"Now" is what most players see (classic battles, since `StationConfig.RUMBLE_OPEN` is off). "Rumble" is what admins see,
and everyone once it is on.

### 1. Loading cover (`LoadCover.client.luau`, `WORDS` and `TIPS`)

"Jungle Rumble!", a sweeping bar, and one line that changes: "Opening your save..." then "Building your ranch..." then
"Calling the animals...". While another server still holds the save: "Your save is still closing on another server. This
takes a moment, and nothing is lost." Under it one of the four tips, unchanged.

### 2. Welcome card (new; whole screen)

"Jungle Rumble!" / "THE PROFESSOR" / "The Legion is at the castle! Come with me and I'll show you how to stop it."
Button: "Let's go".

### 3. Team card

"THE PROFESSOR", chip "ON LOAN · 3 BATTLES". "A team has three classes: Attack hits hard, Defence takes the hits,
Utility heals. Borrow mine!" The four borrowed legends with their names and classes. Button: "To battle".

### 4. Three battles (`HudIntro.luau`)

No cards teach fighting; the battles do. A stage label reads "Battle 1 of 3".

Now (classic). Each lesson holds the fight; its card adds "The battle waits for you".

| Battle | Lesson | Mouse and keys | Phone |
| --- | --- | --- | --- |
| 1 | Click | "Click an enemy: the one you click takes the hit (0 of 10)" | "Tap an enemy: the one you tap takes the hit (0 of 10)" |
| 2 | Hold | "A power attack is ready: hold its key until the ring is full" | "A power attack is ready: hold the card until the ring is full" |
| 2 | Stop | "Press its key as the needle crosses the green" | "Tap the card as the needle crosses the green" |
| 2 | Chain | "Press the keys in the order shown" | "Tap the arrows in the order shown" |
| 2 | Titan | "The Titan's finisher: mash its key until the bar is full" | "The Titan's finisher: mash its card until the bar is full" |
| 3 | Shield | "A big attack is coming: press F to raise the shield" | "A big attack is coming: tap the shield" |

Rumble (unchanged from decision 0167). Lesson cards:

- Battle 1: "Your turn! Every animal needs a move." / "TAP! Press when the ring hits the gold." / "STOP! Press when the
  fire reaches the gold." / "COMBO! Press the three arrows in order." / "MASH! Press as fast as you can." / "Bigger moves
  hit harder. They need more presses."
- Battle 2: "New: power cards!" / "A card costs stamina. This bar is your stamina." / "A ★ card costs 2 stamina." /
  "Every press that is not a Miss adds 1 to your chain. This card fires at chain 3." / "A ★★ card is stronger. It costs 4
  and fires at chain 6." / "A chain that is too short wastes the card. Bigger moves have more presses."
- Battle 3: "New: the Legion hits back! First, your turn." / "DODGE! Press the arrow when the ring hits the gold." /
  "BLOCK! Press Space (Tap PRESS, Press A) when the ring hits the gold." / "The (foe) will hit the (animal) very hard!" /
  "The (animal) is on guard: the (foe)'s hit will do half. Now the others." / "Great and Perfect presses and cards fill
  the RUMBLE! meter. Now it is full!" / "RUMBLE! Your whole team charges at once."
- The one thing to do, under a card: "Pick ATTACK." "Pick the first move." "Pick the second move." "Pick a bigger move."
  "Pick a foe to hit." "Hit the same foe." "Hit the (foe)." "Now the next animal: pick its picture, or press ›."
  "Everyone is ready. Press DONE." "Press GO!" "Pick CARDS." "Pick the red Attack ★ card." "Pick the red Attack ★★
  card." "Press BACK." "Pick the (animal)." "Pick GUARD." "Pick the shield. A guarded animal takes half the damage."
  "Press RUMBLE!"
- After a battle's lessons: "Now you choose! Give every animal a move, then press GO." / "Give every animal a move, then
  press GO." / "Give the others a move, press GO, then mash!"

Between battles: "Battle 1 of 3 won!" / "Next: Power attacks" (Rumble: "Next: Cards and the chain"), then "Battle 2 of 3
won!" / "Next: The shield, against the Shadow Dragon" (Rumble: "Next: Dodges, Guard and RUMBLE!"). Button: "Next
battle".

### 5. Goodbye

"The Legion is beaten!" / "The Professor's team heads home. These eggs are for a team of your own." / "3 Meadow Eggs and
300 coins" (Rumble: "3 Meadow Eggs, 300 coins and 9 power cards", "Your cards: 3 Attack ★, 3 Defence ★, 3 Utility ★.",
"Each is a power attack for an animal of its class.") / "One of each class, one rare or better. Your nests are waiting."
Button: "Walk to my eggs" (a replay: "Show me the ranch").

### 6. Walk to the eggs (new, `HudTour.luau`)

A gold line from the player's feet to the next nest, "▼ Your egg" over it. Card at the top: "Your eggs are waiting!
Follow the gold line and open them." / "Eggs left: 3". The player opens each egg at its nest. Each hatch scene ends on
"Joined your team" and a new "Continue" button. The fallback button: "Hatch from here".

### 7. Ranch tour (new, `HudTour.luau`)

The ranch HUD comes back under a dark veil; each card rings the button it talks about.

| Card | Rings | Words | Button |
| --- | --- | --- | --- |
| nests | Eggs | "Eggs hatch in the nests at your ranch. Buy new eggs with coins in Eggs." | "Next" |
| train | Animals | "Train an animal in Animals to make it stronger. It cannot fight until it is back." | "Next" |
| upgrade | Ranch (a phone: More) | "Spend coins in Ranch to make your buildings better." | "Next" |
| goals | the goal strip | "The strip at the top says what to do next, and what you win for it." | "Next" |
| map | To battle | "Time to fight the Legion! The War Map shows every battle." | "Open the War Map" |
| region | (the War Map, Region 1) | "This is Region 1. Press Finish, then Next to fight." | "Finish" |

Then a message: "You are ready!" (a replay: "That was the replay").

## Reused and new

Reused: the loading cover, the Professor's team card, his battles and their lessons, the goodbye, the starter eggs
(one of each class since decision 0168), the eggs' prompts and hatch scene, the guide ring (`HudGuide`), the War Map and
the goal strip.

New: the welcome card; `HudTour.luau` (walk and tour); the save's `tour`; the `intro` request's `done`; the server's
refusal of a first-time skip and its pass-over; the 30 s and 120 s lesson releases; the loading cover's line for each
thing it waits for; "Continue" on any hatch whose animal joins the team by itself; key caps on the welcome and goodbye;
`WORDS` tables. The automatic hatching of the three eggs after the goodbye is gone. The `IntroSkipped` analytics event
is no longer logged, since only a replay can skip.

## Reasoned, not run

Only the pure rules have specs. Not seen on a screen: every card's fit (desktop and phone), the gold line and "Your egg",
the rings under the veil, the War Map under the veil, gamepad and touch, a rejoin and a reset at each step, the refused
battle, and both lesson releases (the Rumble one jumps past the battle's remaining lessons).

## Open choices for SHANNON

1. A classic battle's clicks, presses and shield have no gamepad button. A gamepad player waits 30 s at each of the six
   lessons, about 3 minutes in all. Give classic battles gamepad buttons, or turn Rumble Turns on before this matters?
2. Classic battles teach no cards, chain, Guard or RUMBLE!. Players meet those first in the campaign until Rumble Turns
   is open to everyone.
3. The team card says "three classes" but shows four legends, one of them a Titan.
4. 30 s (refused battle, lesson), 120 s (Rumble lesson) and 20 s ("Hatch from here"): right?
5. Leaving in the middle of the battles starts them again from battle 1. Save each battle instead?
6. The ranch tour only shows; the player is not made to train or upgrade. The goal strip asks for both afterwards.
