# 0178: Animal Stations: family rewards, badges, codes, the Breach for everyone and ready alerts

Date: 2026-12-13. Status: proposed (the owner asked for all five; the numbers are drafts). Tasks: STATION-309 to
STATION-313. It adds save fields, two requests and payouts, so it needs this record.

## Family rewards (STATION-309)

- A family is one species: its plain animal and every variant an egg can give. Robux, beta and retired variants are
  left out, so every family can be finished. Families have 4 animals (flamingo: 5).
- It is finished when the player owns all of them **at the same time**. The save has no record of "ever owned"
  (`met` also lists animals only seen), so releasing and fusing can only set a player back.
- Claimed once per save and species, on the Seen tab (`claim_family`, checked by the server): 40 wave pays, 20 samples
  and 2 of the player's best egg.
- Before trading is ever turned on, look at this again: friends could lend animals to finish each other's families.

## Badges (STATION-310)

- First hatch (the save holds an animal), first Titan (it holds a Titan), and one for each of the ten region bosses
  (the best battle is past it). The best battle is shared with Rift Dive, so clearing wave 10 there counts, as it does
  on the War Map.
- Awarded by the server from the save after its changes, so a save that earned them earlier gets them at join.
- Ids are in `StationConfig.BADGES`. 0 means not created: skipped.

## Reward codes (STATION-311)

- A box under the wheel in Gifts. Case and spaces round the code do not matter. At most 24 characters: letters,
  digits, `_` and `-`.
- One redemption per save per code; a save remembers 100, then takes no more. The request costs 4 of the request
  budget, so about one try a second.
- The list is server only (`src/stations/Codes.luau`): `WELCOME` (5 wave pays, 5 samples) and `STATIONS` (one egg, the
  one below the player's best).
- Live codes: the `codes` config, capped at 50 wave pays, 50 samples and 3 eggs ("best" or "below").

## The Breach for everyone (STATION-312)

- A player with a Titan in its slot is unchanged. Anyone else sends their strongest animal, one that is not training if
  they have one, with their War Camp.
- The boss's health is still sized from who joins. `MIN_HEALTH` goes from 1,000 to 100 (this replaces that row of
  decision 0148): one young animal could not reach 1,000, so a new player alone could never win.
- An animal that is not a Titan gets the chest for any damage: beside big Titans it cannot reach `HELPER_PCT`.
- Prizes are unchanged and counted in the player's own wave pays. A new player alone who wins is first: 13 wave pays
  (520 coins at the start), 25 samples and an egg, once an hour.

## "Your animals are ready" alerts (STATION-313)

Off until the setup below is done. Then:

- When a player leaves, the server notes when to remind them: when the last egg still hatching is ready; with no egg
  hatching, when the first training animal gains its next level; never sooner than 30 minutes. Nothing waiting: nothing.
- The note is in a MemoryStore list (the user id and the time, gone a day after it is due). Every running server looks
  once a minute and sends what is due through Open Cloud. Joining removes the note.
- The HUD shows Roblox's own opt-in prompt once a session, after the tutorial, right after a player starts an egg or a
  training.

What cannot work:

- **Nothing is sent while no server of the game is running.** It goes out when a server next runs, and is dropped a day
  after it was due.
- Roblox sends at most one notification a day per player for a game, only to players 13 and over who opted in, does not
  promise delivery, and asks the opt-in question at most once in 30 days.
- The game needs at least 100 visits and must not be under moderation.
- Secrets are not available in a local Studio playtest, so this can only be checked on a published server.
- A send that fails is not tried again.

## Setup the owner must do

Badges:

1. Creator Dashboard, the game, Engagement, Badges: create 12 badges (first hatch, first Titan, ten region bosses).
   5 a day are free for a game; each one more that day costs 100 Robux.
2. Put each badge's id into `StationConfig.BADGES` (`hatch`, `titan`, `region1` to `region10`) and publish.

Codes (optional, to add codes without a release):

1. Creator Dashboard, the game, Configs: add a JSON config named `codes`, for example
   `{"SUMMER": {"pays": 5, "samples": 5}, "EGGDAY": {"egg": "below", "eggs": 2}}`, and publish the config.

Alerts (all of them, or it stays off):

1. Creator Dashboard, the game, Engagement, Notifications: create a notification string with no parameters, for example
   "Your animals are ready at your ranch!", then copy its asset ID.
2. Creator Dashboard, API keys: create a key with the `user-notification` API, the `write` operation, for this game
   only. Leave "Restrict IP addresses" off (game servers have no fixed address). Roblox expires a key unused for 60 days.
3. Creator Dashboard, the game, Secrets: add a secret named `NotifyApiKey` with that key, domain `apis.roblox.com`.
4. Studio, File, Experience Settings, Security: turn on "Allow HTTP Requests".
5. Creator Dashboard, the game, Configs: add a string config named `readyMessageId` with the asset ID, and publish it.
   Removing it turns the alerts off again.

## Consequences

- `StationProgress.VERSION` is 10 (new fields `families` and `codes`): an older server sends such a save to a newer one.
  Saves without the fields get empty lists.
- Seen in Studio (offline): the codes box, redeeming a code, the family cards and a Breach with a young animal. Badge
  awards, config reads and the alert request have not been seen working. The Luau tests cover the pure rules only.

## If rejected

Each part stands alone: drop its request, module or HUD piece. Keep the two save fields, so claimed rewards and
redeemed codes stay claimed.
