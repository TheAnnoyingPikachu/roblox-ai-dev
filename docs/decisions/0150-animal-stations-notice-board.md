# 0150: The notice board, a letter in the corner, and the beta welcome

Date: 2026-12-03. Status: built (STATION-234).

## Context

SHANNON (2026-12-03): "a popup when you first join the game thats going to welcome you and tell you this is the
beta and about the beta reward"; from the workboard's concepts: "combine E and C, a little letter in the corner
that acts as a mobile notice board and the first message is the intro", then "make it sit in the corner and make
them open it but give it a little effect to make it eyecatching, use forge", "make the actual letter look really
cool and dont put it in a bubble".

## Decision

- A **letter** sits first in the HUD's top-right column: ForgeGUI art (a winged envelope with a paw seal), shown
  bare, no button or bubble round it. While a notice is unread it bobs, flaps, rings out in gold and carries the count.
  Nothing opens by itself: the player taps it.
- It opens a **note** under it in the corner (340 by 440), never over the middle of the screen. An unread notice
  opens straight away; with none unread it lists the notices to read again.
- A **notice** is data in `src/shared/StationNotices.luau`: an id, a title, a line for the list and a few pages
  (title, text, an optional picture). Only the game's makers write them; adding one is adding an entry at the top.
- The first notice is the **welcome**, three pages: hello, what the beta means, the beta reward (a ForgeGUI picture of the
  Sahara Guardian, made from its model's preview, with a BETA ONLY tag). It is seen after the intro, as the HUD is hidden until then.
- **Save**: `Profile.notices`, the ids read, at most `MAX_NOTICES`. **Remote**: the request `notice(id)`, the id one
  of `StationNotices.ids()`. `VERSION` stays: an older server would only drop the list and the letter would call
  again.

## Facts and assumptions

- Fact: the welcome names the game "Jungle Rumble!", SHANNON's answer to the store-name question (2026-12-03).
  Nothing else in the game is renamed yet.
- Assumption: the reward page says the Guardian comes from finishing the month's gifts or the Beta Shop, as
  SHANNON decided the same day. Neither is built: the game still gives it to every beta save (`BETA_GIFT`,
  decision 0117). The text must be made true (the launch plan's step 15) before a public build.

## Not yet

Notices sent without a publish (live config), a gift attached to a notice, the Beta Shop, a beta end date.
