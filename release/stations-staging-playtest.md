# Animal Stations: the playtest on the test place

Gate 4 (`studio/gates.md`), QA sweep REL-15. Only Roblox's own servers show what is below. It needs real people and
real phones. **Not run yet.**

The test place has been published by the Publish workflow (`stations-staging`) since 24 November; the last two runs
on record are 48127263381 (8 December, build `b6f33c84`) and 48354013808 (9 December, build `a6f87298`).

## Before you start

- Publish the build you want to test, and set **Max Players 9** in the place's Game Settings.
- Save that run's `release-manifest.json` artifact as `release/manifests/stations-staging-<run id>.json`.
- **Build stamp** (corner label `build <sha>`, or `[Build] <sha>` in the F9 server log): ______
  A result without it does not count.
- Date: ______  Testers (roles only, no names): ______  Phones (model, system): ______

Keep the F9 server log open on one computer. Write down any red or `[Saves]`, `[Policy]`, `[BestBoard]`,
`[LiveConfig]`, `[StationsServer]` line.

## Checks

| # | Do | It passes when | Result |
|---|---|---|---|
| 1 | On a computer and on a phone: a new player plays ten minutes (buy an egg, hatch, train, fight a wave, collect) | Nothing gets stuck, no menu covers what it asks you to press | |
| 2 | Note coins, animals, eggs and timers. Leave. Rejoin after five minutes | All the same, and the timers have moved on | |
| 3 | Leave and rejoin at once, five times | If the cover says "Your save is still closing on another server", you are in within two minutes with nothing lost | |
| 4 | All evening, watch for "Saving is having trouble" or a kick about your ranch | Neither shows. If one does: the time, the words, what you were doing | |
| 5 | Beat a new best wave, wait three minutes, look at the hub's board | Your name and wave are on it | |
| 6 | Two real phones, one small: thumbs on every button, the notch, every menu, the War Map | Everything can be read and tapped; nothing is under the thumbstick or jump button | |
| 7 | The same phones for ten minutes at your ranch and in the hub | No crash, no long freezes, the phone does not get too hot to hold | |
| 8 | Nine players in one server | Nine ranches, each their own; all can fight at once; note the frame rate and the server's memory (F9) | |
| 9 | A tenth player joins | They get another server, not a kick | |
| 10 | Two players: fight a wave together, then visit each other's ranch and watch the animals walk | Both see the same fight; the herd does not jump or stutter | |
| 11 | Publish a new build while someone is playing | They keep playing or are moved to the new one; their progress is all there; a new joiner gets the new stamp | |
| 12 | Join a brand-new server and open Animals and Eggs at once | Pictures appear within half a minute | |
| 13 | The next day: Creator Hub > Analytics, the onboarding funnel and custom events | The testers' steps are there | |

Also write down anything that felt confusing or slow, with what you were doing.

## Outcome

- [ ] Passed, on build ______
- [ ] Failed: the checks and what broke ______
