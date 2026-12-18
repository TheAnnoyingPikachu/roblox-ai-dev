# 0198: Animal Stations: Wheel Duel, the first in-game build

Date: 2026-12-18. Status: proposed (a rudimentary admin test; every number is a draft from the browser sample, not
playtested in the game).
Tasks: STATION-349.

## What the owner asked

On 16 December the owner picked Wheel Duel as the base of the combat: two reels of cards for every animal. It was
built in the browser first, then given horizontal card reels under a gold frame (the look of the Kaiser-style
sample). On 18 December the owner asked for "a rudimentary in game version of wheel duel v2 horizontal", then, the
same day, to bring it up to that day's browser sample, "Jungle Rumble - Wheel Duel (playable)". This build follows
that sample, except for the stop: the owner then asked for the reels to stop "just like" the first Wheel Duel
prototype (number 2 of the ten Jungle Rumble Arcade prototypes), "a timing skill basically".

## Built

- `WheelDuelRules` (shared, pure): the sample's rules in Luau.
  - **One animal at a time.** Each animal has a MOVE reel (what it does) and an EFFECT reel (a card that amplifies,
    eases or spoils it), set by its role: attackers and the Titan get the attack moves, supports the utility moves
    (Mend, Mark, Sap, Revive), defenders the defence moves (Brace, Taunt, Cover, Ram). The team has one redraw a
    round for either reel. A Skull on the move reel is a whiff.
  - **Stopping is a timing skill** (the first prototype's stop). The reels run at 3.5, 4.3 and 5.2 cards a second in
    the three fights (`SPIN`), surging and slowing in the later two (`WOBBLE`); the effect reel runs the other way,
    17% faster. A stop snaps to the card under the gold frame, so the player lands the card they aim for. It is
    graded by how centred that card was: within 0.12 of a card Perfect, within 0.28 Great, else Loose. A Perfect adds
    a Focus star (up to five) and a Loose stop clears them; the move pays 5% more for each star, and 8% more for one
    Perfect stop on its reels or 20% for two (`stopPay`).
  - **Presses.** The move decides the press (Ring, Needle, Hold or Arrows) and its window. A 3x card (or Half Amp,
    or Clutch Amp) turns the move into its amplified form: a `spread` form takes more presses and hits more targets,
    a `scale` form takes more presses in narrower windows and hits harder. The grade is the share of presses landed
    (all, two thirds, a third, less), paid by `PAY`. A Clutch Amp is one press that fizzles below Perfect.
  - **Bonuses.** Each press graded above a Miss adds 10% to the chain for the animals after it this round; a Miss or
    a Skull breaks it. Bonus cards (Underdog, Opener, Hunter, Vulture, Perfect Pay) and team cards (Cheer, Steady
    Pass) add to it, to a cap of +100%.
  - **The Legion.** Each foe spins its own reels, picks a taunting animal or a random one, and the player parries
    with one ring, or more against an amplified attack; `PARRY` cuts the hit. Bleeds tick each round.
  - **A run of three fights:** The Outer Ring, The Barricade, The Captain (the Ogre Enforcer as the boss). After a
    won fight the player picks one of three reel upgrades (a second slice of a move, a new effect card, or a Skull
    swapped out), and the team heals 40% (the fallen return at 30%).
  - **Sizing.** Foes are sized to the team: health from the team's damage, hits from its average health, and both
    shrink with a team smaller than the sample's four (a new player fields one animal). The bots found the sample's
    own numbers far too soft against the game's animals, and aimed stops make it softer still, so the Legion hits
    twice as hard (`BASE_EDMG`) and has 2.4 times the health (`FOE_HP`).
- `HudWheel` (client): the screen. Admins open it from the admin menu's Spawn tab ("Wheel Duel"). Foe cards, the
  acting animal's two reels in the middle, STOP and GO (Space, the buttons, or a tap on a reel) with each stop's grade
  beside its reel and the Focus stars in the header, the redraw (R and C),
  the target (a tap, its number, or ◀ ▶ and Space), the presses drawn by `RumbleQte`, the foes' reels and parries,
  the reward pick and the end screen. It runs on the client alone and pays and saves nothing. It will not open
  during a battle. The arrow keys are bound through ContextActionService while it is open, because the default
  camera's binding takes them before an InputContext.

## The bots (the spec, 300 runs each, the sample's four animals at level 1)

A bot of skill `p` lands each press with chance `p`, stops a reel on the card it wants with chance `p`/2 (else
anywhere) and Perfect with chance `p`².

| Player | runs won |
|---|---|
| sharp (0.95) | 100% |
| average (0.75) | 97% |
| weak (0.45) | 12% |
| average, never parrying | 23% |
| average, the Titan alone | 97% |

## Not built yet

The battle in the world (models, camera), the server judging the presses, rewards for winning, and winning new
cards outside a run. Each needs the owner's say after they have played this.
