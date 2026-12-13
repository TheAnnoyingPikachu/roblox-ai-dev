# 0184: Animal Stations: the ranch tour and the Professor

Date: 2026-12-13. Status: accepted (the owner asked for both); seen in Studio only. Task: STATION-323. Adds to 0170.

The intro threw a new player into the battle. Now, before the Legion's castle, the Professor shows them their own
ranch: four bubbles, one press each, the camera drifting at each stop, with a line saying what stands there now
(`StationIntro.ranchNow`).

| Stop | The camera | Words |
| --- | --- | --- |
| 1 | Over the gate | "Welcome to your ranch! I'm the Professor. This oasis is your new home, and your animals will live here." |
| 2 | The egg stall and the Hatchery | "Eggs are how animals join you. You buy them at the egg stall, and they hatch in the Hatchery's nests." |
| 3 | The meadow and the Barn | "Your team walks this meadow. All your other animals rest in the Barn." |
| 4 | A training ground | "Out in the valleys are six training grounds. Animals grow stronger there, even while you are away." |

The castle's first bubble no longer introduces him: "But there's trouble. See that castle? ..."

- It is part of the intro, so a new player cannot skip it, and "Replay the intro" shows it again.
- The server sets `RanchAt` (the ranch's middle) on the player; "intro look" streams the far training ground in.
- **The Professor** is the game's painted meerkat in a lab coat, glasses and a bow tie, a picture standing by his
  words: the intro's bubble, the battle's lesson cards and the tutorial's cards. The picture is rendered in Blender
  from `creature_meerkat_forge` and shows once its id is in `Style.ICONS.ui_professor`.
