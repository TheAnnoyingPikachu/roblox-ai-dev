# 0149: The Wave Portal menu and the campaign's War Map

Date: 2026-12-03. Status: built as a framework (STATION-232).

## Context

SHANNON marked the waves-overhaul board (2026-12-03): spine C (a campaign, then an endless climb) loved, and
"we do a warmap for the campaign and the rift dive endless spire first". From the portal menu concepts they picked
portal home C and the flow "portal home c opens to the world view that opens to the war map and finally the launch
panel before starting", "use forge to make it look awesome and like the other menus".

## Decision

- The Waves window becomes the **Wave Portal**, a sheet with tabs down the side: Campaign, Rift Dive, Modes, Events.
- **Campaign** is the first ten stages: ten regions of ten battles (waves 1 to 100), each region's last battle its boss.
  A battle is the wave of the same number, with its own fight, stars, first-clear and replay pay: nothing changes on
  the server. The tab opens on the **world view** (the ten regions on one painted land, stars each, locked ones shut),
  a region opens its **War Map** (its battles on a road to the boss's fort, the picked one under the map with Next),
  and Next opens the **launch panel** (who is coming, the power match-up, pay, the Ranger's loan, the portal's ring,
  invites, Fight).
- **Rift Dive** holds the old climb (stages, road, party) until the spire is built, so waves past 100 stay playable.
- **Modes** shows SHANNON's picks as locked tiles (Boss Rush, Last Stand, Titan Duel, Daily Hunt, War Path, Weekly
  Warlord, Expeditions); **Events** the Breach's next hour and the Weekly Warlord to come.
- The art is ForgeGUI (tab icons, a boss helmet, a padlock, the next battle's banner, the world map, a map for each
  region), the hud_coin as the style reference, as the other HUD icons (`docs/assets/register.md`).

## Not yet

The road's forks, the Hex Curses, squads from the hub's matchmaker, the Rift Dive spire, the other modes, and the
single isolated ranches SHANNON wants next.
