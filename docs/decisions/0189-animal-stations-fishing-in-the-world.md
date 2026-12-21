# 0189: Fishing is played out on the pond

Date: 2026-12-14. Status: proposed (built on the branch; SHANNON tries it in Studio). Task: STATION-340. Changes the
minigame of 0159; its bait, catches, odds, prizes, upgrade and remotes stay as they are.

## Context

SHANNON asked for "a mock up for a more immersive fishing minigame? one that isnt just a screen?", played the page, and
said: "this fishing game concept is awesome! can you make it in the game in the games appropriate style and such, i
really like the animations of pulling the thing out the water and such".

## Decision

- **No panel, no reel bar.** The prompt puts a rod in the player's hand and swings the camera behind them. They point at
  the water, hold and let go to throw; a shape rises to the float (its width is the catch's tier); nibbles; the float
  goes under; a strike within a second hooks it. The catch then jumps out of the water, lands on the jetty, opens, and
  the card says what it was.
- **The fight** (`FishingRules.hook` and `fight`): reel while it rests, holding the rod against the side it pulls to (half
  speed otherwise); reeling while it runs strains the line; letting go eases the line and gives some back. The same
  `Reel` numbers drive it: `fill` is the seconds of good reeling from nothing, so `minReel` and the server's checks are
  unchanged; `speed` sets how hard and long it runs; `zone` is now the line's strength (strain x (0.26 / zone)^2).
- **Aim does not change the catch.** The server rolls it at `fish_cast` as before. The mock-up's "throw at the shape you
  want" would change what can be won and cannot be checked by the server, which never sees the reel: not built.
- **Looks:** the rod, line, float, shapes, splashes, pouch, jar, charm and chest are client parts (`FishingScene`); eggs
  are the game's egg models (`Portraits`). No new assets.

## Consequences

- Fact (simulated, not playtested; a player reacting 0.22 to 0.44 s late): at power 100 landed 100% of tier 1, 76% of
  tier 3, 13% of tier 5; at power 250, 95% of tier 5 and all below. 0159's reel: nearly all, about half, about 1 in 10.
  Middle catches are somewhat easier than before. A landing takes about 3 to 10 seconds.
- Fact: a changed client can still do only what 0159 already said: land every catch it hooks.
