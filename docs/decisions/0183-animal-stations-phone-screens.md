# 0183 Animal Stations: phone screens

Status: accepted. The owner, 2026-12-13: finish the phone screens the QA sweep found broken, "i grant you freedom to
alter stuff to make a good phone version".

On a compact screen (`Style.compact`: touch, or under 560 units tall):

- A menu takes the screen, under a 52-unit header band. It had 170 units of 366 for its page; it has about 230.
- The War Map's world view is ten region cards after the way on, the daily bounty and the weekly tower; there is no
  painted map. A region's ten levels are one row. "Start" stays on the foot of the launch page.
- An animal's page is two columns: the animal on the left, its team button and stats on the right.
- Ranch buildings stand two to a row. The egg shelf comes before the hatchery unless an egg waits to be opened.
- The welcome letter opens from the top, wider and only as tall as the screen, with smaller art.
- Messages run along the top, 300 wide, clear of the dock and "To battle".
- The fishing panel is scaled to fit, at the foot of the left side.
- The hatch scene's Skip and end buttons stand on the screen at full size. On every screen size it now waits for the
  player: it no longer closes itself after 14 seconds (sweep finding PHN-8).
- The walking stick and jump button are off while a menu or the letter is open.

Looked at in Studio on a simulated iPhone 14 only. No real phone, tablet or portrait screen has been tried.
