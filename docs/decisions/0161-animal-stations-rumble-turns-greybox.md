# 0161: Rumble Turns, the greybox of the turn-based team battle

Date: 2026-12-05. Status: proposed (a greybox for SHANNON's feel gate; every number is a draft). Task: STATION-253.

Changed by 0164: animals act in team order (no reordering), and an item rides on the attack or Guard instead of taking
its place.

## Context

SHANNON picked Rumble Turns from the combat prototypes as the game's team battle, then answered the Workboard's
Gameplay tab: 90 questions (`answers/gp_*`), 31 of them with a note. The last, `gp_next`, chose "A greybox in Roblox
Studio", with the note "make it in studio with just basic looks for now, then once its peoven we will forgegui it all".
This is that greybox: the whole loop playable in the game, admin only, plain looks, nothing paid.

## Facts (SHANNON's answers this build follows)

- **A turn:** plan every animal in the order it acts (a move, an item or Guard; `gp_actions`, `gp_reorder`: Change plan
  starts over), put at most one power card on each, sell at most one card (`gp_sell_turn` note: once a turn), press GO,
  then press every move's presses as one chain. A move's presses are its class's (`gp_qtes`: attack, defence and
  utility never share one). A card fires straight after its animal's presses if the team's chain so far has reached its
  stars' number, 3, 6 or 9 (`gp_numbers`, `gp_chain_scope`, `gp_card_when`); then its own shuffled presses decide how
  hard it hits (`gp_card_move` note). A card whose number is not reached is wasted (`gp_combo_need`).
- **Grades:** Perfect, Great, Good, Miss, windows 80, 160 and 280 ms (`gp_windows`); a Miss pays nothing
  (`gp_grades`) and its share of the move is lost, the rest still plays (`gp_miss_move`).
- **Cards** (`gp_card_what` note): a suit and stars; the animal plays its own power attack of that many stars. Power
  x2, x3.5, x6 (`gp_power`); cost 2, 4, 6 stamina (`gp_stam_costs`); sold for 1, 2, 3 (`gp_sell_value`). A ★ hits one
  foe, more stars hit more foes harder (`gp_attack` note). Defence and Utility cards do power attacks only for now
  (`gp_defence`, `gp_utility` notes) and may ride on an item or Guard; an Attack card needs a move (`gp_card_item`).
- **The hand** (`gp_hand` note): draw 4 at the stage's start, pick one or two of a random 4 after each level, the hand
  carries between the levels of a stage. A card played or wasted is back next battle (`gp_keep`).
- **Stamina** (`gp_stam_pool`, `gp_stam_flow` note): one team pool, 4 to start, +2 a turn; the Stamina stat makes it
  bigger. Guard (`gp_guard` note): half damage and 1 stamina back, and a Defence animal on Guard takes the hits meant
  for its teammates.
- **Combos** (`gp_combo_kind` note: "putting the same card cost on each creature is what makes a combo"): two or more
  fired cards of the same stars make a joint attack after all the cards and a big Rumble boost (`gp_combo_give`), shown
  while planning (`gp_combo_show`).
- **The Rumble meter** (`gp_rumble_*`): the team's, filled most by cards (more by stars), then Perfects, combos,
  knockouts and Perfect dodges; RUMBLE! is a button on the planning screen, the Titan leads the whole team and the
  player mashes for extra hits; kept through a stage, emptied at its end.
  Changed by 0163: a score meter, S when full, then on past full to SSS, Z and ZZZ.
- **The Legion:** every foe's next attack and target show while planning (`gp_intent`, `gp_target`); one dodge a hit
  (`gp_dodge_length`), one of four directions for swings and arrows, Stop for big hits (`gp_dodge`, `gp_dodge_dirs`);
  Perfect no damage and a small hit back, Great none, Good half, Miss all (`gp_dodge_grades`). Elites and bosses have a
  card, face up (`gp_foe_cards`). An attack on a fallen foe moves to the nearest (`gp_overkill`).
- **A stage** (`gp_foes` note): ten levels back to back, harder as they go: two waves of 3 to 6 at first, a few waves of
  three and a boss at the end. Health carries over, every level starts each animal on at least 25% (`gp_hp` note). A
  loss goes back to the stage's first level (`gp_lose` note). Leave ends it (`gp_flee` note).
- **Team and stats:** four, the Titan in the sequence (`gp_team`, `gp_titan` note). Speed widens the dodge windows,
  Mana strengthens cards, Stamina adds to the pool, the rest as in wave fights (`gp_stats`).
- **Items** (`gp_item_*`): two slots filled before the battle, from the four (Revive Feather, Healing Pods, Smoke Gourd,
  War Horn); using one takes that animal's turn, no presses.
- **Look and pace:** side-on, the team left and the foes right (`gp_camera`; changed by SHANNON 2026-12-06,
  STATION-255: the camera stands behind the team, and while planning it flicks to a frontal close-up of the animal
  or foe the menu is on, which glows; the menu moves by left and right; presentation only, no new decision); a
  close-up on every fired card (`gp_cutscene`); x2 and Skip (`gp_speed`); four big buttons on a phone (`gp_phone`); no timer alone (`gp_timer`); a
  letter grade for each level (`gp_grade`).

## Decision (what the greybox is)

- `src/shared/RumbleRules.luau`: the rules, pure and deterministic from a seed (`new`, `check`, `presses`, `combos`,
  `resolve`, `ready`, `dodge`, `pick`, `restart`), with `tests/RumbleRules.spec.luau`.
- `src/stations/Rumble.luau`: one live battle a player, in a free battlefield arena; it stands the team and the foes,
  plays the rules' events out on the models (lunges, spells, hits, health) and tells the client.
- `src/stations-client/HudRumble.luau`: the screen in the fight's dark glass: the top bar (stage, stamina, meter,
  RUMBLE!), the team's and the Legion's plates, the hand, the planning menu with a review of the chain, the presses, the
  feed with x2 and Skip, the level's card pick, and the loss and clear panels. Entry: Admin, Spawn tab,
  "Rumble Turns (greybox)", then two items.
- **Remote contract** (rule 8): new router actions `rumble_start` (admin only, items), `rumble_turn` (the plan, the
  grades, the RUMBLE! mash count), `rumble_dodge` (grades), `rumble_pick` (card ids), `rumble_again`, `rumble_speed`,
  `rumble_leave`; the server's message kind `rumble` carries the battle and the events. Plans and grades are short
  strings the server parses strictly (`RumbleRules.decode`, `decodeGrades`).
- **Pays nothing and saves nothing.** The grades are the client's own (a `shortcut:` comment marks it): before a Rumble
  battle pays anything (rule 4), the server must time the presses itself.

## Assumptions (my draft choices; change any at the checkpoint)

- A test deck of 12, ★ ★ ★★ ★★★ of each suit, so every star can be tried; `gp_starter`'s three ★ of each suit is for
  the real game.
- Four fixed moves a class, of 1 to 4 presses (`gp_weight`: 4), instead of a pool of six to pick from (`gp_moves`).
- The presses are Tap (attack), Stop (defence), Combo of arrows (utility) and Mash (the Titan); Hold, Trace and Spin
  (`gp_qtes`) come later.
- The Titan takes no card (`gp_titan_suit`), moves in the sequence, leads RUMBLE!, and joins a combo of three or more
  cards with its own power attack (`gp_titan` note).
- Not built: the bench and Swap (`gp_bench` note: once the loop is proven), Defence cards pulling a foe's target,
  easy and auto modes, squads, rewards, chests and card packs, the Professor's lessons, cutscene flipbooks.
- Numbers tuned by a run simulation of the rules (a player who presses at 85% clears all ten levels every time; at 70%
  about a third get past the boss; at 55% none get past level 9). Turns a level: about 3 early, 6 to 8 late, 11 at the
  boss.

## Questions for SHANNON (the checkpoint)

1. **What makes a card fire.** The answers give two rules: the team's chain reaching 3, 6 or 9 (`gp_numbers`), and the
   `gp_grades` note, "a one star card would need an A score QTE string but a three star card would need an S+ or Z score
   string". Built: the chain number decides if it fires, its own presses how hard. Recommended: keep it, and show the
   presses' letter on the card's hit. If rejected: a card fires on its presses' letter (★ A, ★★ S, ★★★ S+).
2. **Does a Miss break the chain?** `gp_good` says only a Miss breaks it; `gp_miss_rule` and the `gp_miss_move` note
   say a Miss adds nothing and breaks nothing. Built: adds nothing, breaks nothing. If rejected: a Miss sets the chain
   back to 0.
3. **Stamina a turn.** The `gp_stam_flow` label says +3 and a cap of 10; its note says +2. Built: +2, a cap of 10 plus
   the Stamina stat's room.
4. **When cards are picked.** The `gp_boons` note says at the end of each turn, the `gp_hand` note after each level.
   Built: after each level, one or two of four.

## Consequences

- The Professor's intro, wave fights and the Breach are unchanged; the greybox takes an arena only while it runs.
- Art (ForgeGUI), rewards and the real deck wait for SHANNON's feel gate on this build.
