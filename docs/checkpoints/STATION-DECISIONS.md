# Animal Stations: ten decisions to close before the public release

QA sweep REL-14 (decision 0168, batch 9). You answered these earlier and the game does not match, or the feature is
live and its record still says "proposed". For each, answer **build before release**, **after** or **dropped**. Until
you answer, nothing changes and no status line is edited.

| # | What was decided | As it is now | Recommendation | If you choose otherwise |
|---|---|---|---|---|
| 1 | Ranch and hub music, own fight tracks, own hit and training sounds (0121 answers 22 to 24, 0123 build 7) | Not built. Fights use Roblox library tracks; the ranch and hub have no music | After | Before release: a task to make them in ForgeGUI (credits), each sound registered |
| 2 | Automatic translation and a few big languages before launch (0121 answer 43, 0123 build 9) | Not built: every sentence is put together in code | After, once the words stop changing with Rumble Turns | Before release: a task that moves the built sentences into a table |
| 3 | One pull request accepting the merged tasks (0121 answer 33, 0123 build 10) | No Stations task is accepted | Build, after the playtest (row 5): accept per milestone, each with its CI run, build stamp and playtest note, by someone who did not write it | Dropped: the repo's own gate is never met for this game, and that needs writing down |
| 4 | Launch with the Robux shelf hidden (0121 answer 47) | Done in code: a product card shows only once it has a product id, and none has | Close it | Show "Coming soon" cards again (undoes batch 7, REL-10) |
| 5 | Phones and lag checked, then a session with friends (0121 answer 49, 0123 build 11) | The checklist is written (`release/stations-staging-playtest.md`), not run | Build before release | The public finds what only a real server shows |
| 6 | The beta universe becomes production and keeps its saves (0121 answer 44) | Replaced on 9 December by your choice that public players start on a fresh store (SRV-7); not built | Build before release, and note it in 0121 | Keep today's store for good: remove the production-store option instead |
| 7 | Kids and Select, a Mild rating (0121 answer 38) | By hand on Roblox's site, not done. The word JACKPOT and the reels may raise the rating; you chose to re-skin them before launch, not built yet | Build before release | The game reaches fewer young players |
| 8 | The Breach (0148): "proposed; the numbers are drafts" | Live for every player, every hour, paying chests and eggs | Accept the numbers as they are and mark it accepted | Say which numbers; it stays live meanwhile |
| 9 | The Fishing Hole (0159): "proposed" | Live for every player, paying eggs and items. Its best egg is now worth far more than when it was set (0168, batch 8) | Decide that egg, then accept | Say which numbers; it stays live meanwhile |
| 10 | Rumble Turns (0161 to 0166): "proposed; every number is a draft" | Open to every player since 13 December (`RUMBLE_OPEN` is true); only its unpaid test (`rumble_start`) is admin only. Decision 0199 (proposed) replaces its card combat with Wheel Duel v5 | Accept at the switch-on, after its Studio and phone check | It stays admin only, and the public keeps the wave fights |
