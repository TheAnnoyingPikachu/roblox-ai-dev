# 0198: Animal Stations: Wheel Duel, the first in-game build

Date: 2026-12-18. Status: proposed (a rudimentary admin test; every number is a draft from the browser sample, not
playtested in the game).
Tasks: STATION-349.

## What the owner asked

On 16 December the owner picked Wheel Duel as the base of the combat: a reel of cards for every animal, attack cards
on the top reel and power or ability cards on the bottom one, all the animals stopped in a row, then a chain of
presses, each one decided by that animal's bottom card. It was built in the browser first, then given horizontal
card reels under a gold frame (the look of the Kaiser-style sample). On 18 December the owner asked for "a
rudimentary in game version of wheel duel v2 horizontal".

## Built

- `WheelDuelRules` (shared, pure): the browser rules ported to Luau.
  - Each fighter (the team, then the Titan) has a top reel of six attack cards (one, two, three and four stars; the
    names are `RumbleRules.MOVES`) and a bottom reel of six power cards (four of its role's, two Fumbles).
  - A stop coasts up to `COAST` of a card either way. Two nudges a duel, one more for a chain of only Great or better
    (up to `NUDGECAP`).
  - The power row pays like a slot line: the same symbol on two, three or four fighters is +15%, +30% or +50% for
    them; four is a jackpot, which adds a team hit. A Wild matches any symbol.
  - Every press that is not a Miss adds a link (`LINK`, 10%) for the next fighters; a Miss resets the chain; a
    Fumble has no press and neither adds nor breaks.
  - The Legion says what it will do before the stops; one foe a round has a power attack, which the player parries
    (`RumbleRules.LET`). A boss's power attack hits the whole team.
  - Press grades and pay are `RumbleRules`'s (`judge`, `comboGrade`, `mashGrade`, `PAY`, `LET`).
  - Squads: Scouts, Vanguard and Warband (with the Ogre Enforcer as a boss). Foes are sized to the team: health from
    the team's damage, hits from its average health, so a duel is as hard at any level. One duel is one fight, so
    the squads are tougher than the browser's, whose run of three fights carried health from fight to fight.
- `HudWheel` (client): the screen. Admins open it from the admin menu's Tests tab ("Wheel Duel"). Enemy cards with
  their plans, the four fighters each with two horizontal card reels, STOP (Space, the button, or a tap on a reel),
  the nudge choices, the chain drawn by `RumbleQte` (Ring, Needle, Hold, Arrows, Mash) and the Legion's turn with
  its parry. It runs on the client alone and pays and saves nothing. It will not open during a battle.

## The bots (the spec, 200 duels each, the browser sample's team at level 1)

| Scouts | won |
|---|---|
| sharp | 100% |
| average | 99.5% |
| weak | 50% |
| average, stopping blind | 77% |
| average, never parrying | 61.5% |

Average players win the Vanguard 84% and the Warband 58%; sharp players win the Warband 100%.

## Not built yet

The battle in the world (models, camera), the server judging the presses, rewards, a run of fights, winning new
cards, and the deck building the browser sample sketched. Each needs the owner's say after they have played this.
