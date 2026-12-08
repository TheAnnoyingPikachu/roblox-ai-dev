# 0166: Rumble Turns: the campaign's 100 battles in ten regions, and the intro that teaches it

Date: 2026-12-08. Status: proposed (a plan for SHANNON's checkpoint: the regions' foes and bosses are built as data
for the admin greybox, nothing else; every number is a draft). Task: STATION-280.

## Context

SHANNON, 2026-12-08: "lets start by making a new 100 waves in the new fight style for the campaign, can you plan 100
levels in the new combat system and 100 level campaign, and then after thats done we need a new introduction that
fits with the new combat system".

SHANNON's Gameplay answers on the Workboard (2026-12-05) that shape it:

- Where: "Campaign first, then every mode once it's fun".
- Foes: "we're gonna make each stage a string of ten back to back levels ... each stage of ten getting harder as it
  goes on, so id say the start is like 2 waves of 3 to 5 or 6 at a time maybe and by the end its a few waves of three
  then a boss".
- Losing: back to the start of the stage. Leaving: "backing out during any of the one through ten gives you the
  rewards but sends you back to the start of the ten battles".
- Health carries: "items and utility to heal but each level of a stage puts you on 25% at a minimum".
- The hand: "mixed deck draw 4 at the start of your ten waves and pick one or two from a random 4 each level in a
  stage, hands carry over between levels of a stage".
- Rewards: cards only from chests; "card packs will be introduced".
- Teaching: "In the Professor's three battles: moves and presses, then cards and the chain, then dodges and Rumble".
  Unlocks: "Cards from the second battle; selling and combos after the first boss".
- The Ideas tab's arc: regions 1 and 2 on day 1, regions 3 to 6 in week 1, "a new Legion trick in each, every region
  easy at its start and hard at its boss", "the Warlord at battle 100".

## Facts (the code at 67fc56e3)

- Rumble Turns had one stage: ten levels (`RumbleRules.WAVES`), three foe pools and one boss, the Ogre Commander.
- A foe is sized from the player's own team (health 3.35 to 6.5 of the team's average hit from level 1 to 10, a hit
  11% to 22% of its average health), so a stronger team meets stronger foes.
- The War Map (decision 0149) already draws ten regions of ten battles: Sunny Meadow, Acacia Plains, Kopje Ridge,
  Dusk Marsh, Banner Badlands, Dragon Scorch, Iron Cliffs, Ogre Highlands, Golem Canyon, Burning Fields. Their
  battles are today's real-time waves 1 to 100.
- The Legion has 18 foes with models (`StationConfig.FOES`). Two foes this plan names have none: the Banner Lord and
  the Legion Warlord.
- The intro (decision 0158) is three real-time battles with the Professor's team, then three starter eggs.

## The plan

### One region is one stage: ten levels, back to back

100 battles = 10 regions x 10 levels. Every region uses SHANNON's shape (built: `RumbleRules.WAVES`):

| Level | Waves | Foes in each wave | Led by |
|---|---|---|---|
| 1 | 2 | 3, 3 | |
| 2 | 2 | 3, 4 | |
| 3 | 2 | 4, 4 | |
| 4 | 2 | 4, 5 | an elite in the last wave |
| 5 | 2 | 5, 5 | an elite |
| 6 | 2 | 5, 6 | an elite |
| 7 | 3 | 3, 3, 3 | an elite |
| 8 | 3 | 3, 3, 3 | an elite |
| 9 | 4 | 3, 3, 3, 3 | an elite |
| 10 | 3 | 3, 3, the boss and two guards | the region's boss |

25 waves and 90 foes a region; 250 waves and 900 foes in the campaign. The foes of levels 1 to 3, 4 to 6 and 7 to 10
come from three pools that widen (built: `RumbleRules.STAGES`). Which foe stands where is drawn fresh each run.

### The ten regions

| # | Region (stage name) | Battles | New here | Its trick (not built) | Boss |
|---|---|---|---|---|---|
| 1 | Sunny Meadow (The Vanguard) | 1 to 10 | Shadow Knight, Shadow Archer, Heavy Knight | Read the Legion | Ogre Enforcer |
| 2 | Acacia Plains (The Charge) | 11 to 20 | Cavalry, Berserker | The charge | Cavalry Commander |
| 3 | Kopje Ridge (The Siege) | 21 to 30 | Shieldbearer, Crossbow Troop | Shield wall | Dark Drake |
| 4 | Dusk Marsh (The Dark Host) | 31 to 40 | Darkcaster, Battle Priest | Dark magic | Necromancer |
| 5 | Banner Badlands (The Black Banners) | 41 to 50 | Ogre Enforcer in the ranks | Banners | The Banner Lord (stand-in: a boss-sized Berserker) |
| 6 | Dragon Scorch (The Drake's Shadow) | 51 to 60 | Dark Drake and Necromancer as elites | Fire | Shadow Dragon |
| 7 | Iron Cliffs (The Iron Tide) | 61 to 70 | Cavalry Commander as an elite | Armour | Shieldbearer Commander |
| 8 | Ogre Highlands (The Ogre March) | 71 to 80 | ogre elites | Stun | Ogre Commander |
| 9 | Golem Canyon (The Golem Wall) | 81 to 90 | both commanders as elites | Quake | Siege Golem |
| 10 | Burning Fields | 91 to 100 | every commander and the Siege Golem as elites | The Warlord's court | The Legion Warlord (stand-in: the Ancient Alpha Dragon) |

Every one of the 18 foes is in a region, and no boss comes twice.

### A new trick each region (proposed rules, one line each)

Learned in the region's first level, tested at its boss. None is built.

1. **Read the Legion.** Nothing new: arrows show who each foe will hit and with what, an archer's Volley is three
   dodges, the boss's Smash is a Stop dodge and its Doom Slam card shows a turn ahead, so Guard.
2. **The charge.** Riders strike first: at the start of each wave every rider attacks before the player's first turn.
3. **Shield wall.** A Shieldbearer covers the foe beside it: a hit aimed at its neighbour lands on the shield. Moves
   that hit everyone, the Sweep card and a new Pierce card (promised in decision 0163) go round it. The Dark Drake
   stands behind two Shieldbearers.
4. **Dark magic.** A Battle Priest heals the most hurt foe each turn. The Necromancer raises each fallen guard once.
5. **Banners.** A wave's elite carries a banner: while it stands, every foe hits a quarter harder. The Banner Lord's
   fallen guards get up once.
6. **Fire.** A dragon's breath hits the whole team (a dodge for each animal) and a hit let through burns for two
   turns. Mend and the Acacia Pods put it out.
7. **Armour.** Armoured foes take half from moves of one or two presses. Heavy moves and cards hit in full.
8. **Stun.** An ogre's Smash let through stuns: that animal can only Guard next turn.
9. **Quake.** A golem winds up for a turn (shown), then hits the whole team; Guard halves it. Golems are armoured.
10. **The Warlord's court.** Every trick, the earlier bosses back as elites, and the Warlord in three phases: a new
    move at two thirds and at one third of his health.

### How strong a battle is (recommended, not built)

Battle `n` is as strong as today's wave `n` (`LevelRules.power`), weighed against the team's power
(`BattleRules.teamPower`): the match-up the War Map's launch panel already shows. At an even match it is the fight the
greybox plays now; a stronger team finds it easier. The growth inside a stage stays as built, which gives the saw-tooth
SHANNON loved: each region starts easy and ends hard, and the next one steps back while its trick takes over. The
egg unlocks (battles 5, 10, 20, 40, 80, 100) and today's prices then keep their meaning. Region 1 needs softer numbers
for a new player (see Measured).

### What a battle gives (recommended, not built)

- Pay: the coins, player XP and samples of today's wave of the same number (the first clear in full, 40% on a
  replay), and a chest of cards at each boss.
- Stars: one for the win, one with nobody knocked out, one for an overall rating of S or better.
- A level beaten counts for good (its pay, its stars, what it unlocks) even when the run ends before the boss; only
  the run goes back to level 1.
- Unlock ladder: cards from the first battle of your own; Sell and combos after the first boss (SHANNON); items from
  region 2; move cards from region 3; ★★ cards in chests from region 2 and ★★★ from region 5; the Titan at the second
  boss, as today's goal already pays one.

### The new intro: the Professor's three Rumble battles (not built)

The Professor's team as now (Sphinx Jackal, Gemshell Tortoise, Phoenix Flamingo, War Elephant), which cannot fall.
Each battle is one wave, each lesson stands still until it is done, Skip works throughout. About four minutes.

| Battle | Against | Teaches | How |
|---|---|---|---|
| 1 | three Shadow Knights | moves and presses | Turn 1: each animal's lightest move, one press each, so the four presses come one at a time (Tap, Stop, Combo, Mash). Turn 2: heavier moves have more presses. No cards, no stamina shown; the team blocks by itself. |
| 2 | two Shadow Knights and a Heavy Knight | cards and the chain | A hand of three ★ cards and 4 stamina. Put the Attack card on the Jackal: "every press that lands adds 1 to the chain; this card needs 3". Then a ★★ card that needs 6, so heavy moves are picked to reach it; the review shows a card that would be wasted. |
| 3 | the Dark Drake and two guards | dodges and RUMBLE! | Their turn: arrow dodges, then a Stop dodge, then Guard against the card it shows. The charge starts nearly full; the next turn fills it, RUMBLE! is pressed, and the team's finisher ends the fight. |

Then, as now, the legends go home and the three starter eggs hatch on the spot. With them come the nine starter cards
(three ★ of each suit). Nothing in the intro depends on a press's grade (it cannot be lost and gives the same eggs), so
it can open to every player while the grades still come from the client.

## Built now (STATION-280)

- `RumbleRules.STAGES`: the ten regions' pools, elites, bosses and stand-in names, in place of `POOLS` and `BOSS_ID`.
  `RumbleRules.new(team, titan, items, seed, at)` starts stage `at`; the battle carries `stage`; a restart keeps it.
- The admin picker has a Region button (1 to 10), sent to `rumble_start` as a number in its string ("pods,horn,7").
- Nothing else changed: foes are still sized from the team, so every region can be tried with any test team; nothing
  is saved or paid; Rumble Turns is still admin only.

## Measured (2026-12-08, a bot on the rules, 20 runs a region, the Lion, Rhino, Flamingo and Elephant)

The bot uses each animal's heaviest move on the first standing foe: no cards, no items, no Guard, no RUMBLE!.

- Great presses and Great dodges: clears every region, 20 of 20, in 48 to 60 turns (8 to 13 of them on level 10).
- Good presses and Good dodges: clears 4 of 200 runs; it falls on levels 9 and 10 in regions 1 to 4 and 7, and on
  levels 7 to 10 in regions 5, 6, 8, 9 and 10.
- Great presses, every dodge missed: falls on levels 8 to 10 in regions 1 to 4 and 7, on 5 to 9 in the others.
- Good presses with light moves, every dodge missed: falls on level 3 to 5 everywhere.

So by their foes alone regions 5, 6, 8, 9 and 10 are the hard ones, and a new player who plays "Good" without cards
does not finish region 1 at these numbers. Not measured: play with cards, items, Guard or RUMBLE!.

## Questions for SHANNON (the first answer is Claude's suggestion)

1. **What sets a battle's strength?** The battle's number against your team's power (as above) / sized from your own
   team as the greybox is / sized from your team but never weaker than the battle's number.
2. **The ten regions' foes and bosses:** as listed / change some.
3. **A trick in each region:** build them one region at a time, in order / only four (regions 3, 5, 7, 9) / none at
   launch.
4. **The two bosses with no model** (the Banner Lord, the Legion Warlord): stand-ins now and models later / models
   before launch / swap them for bosses that exist.
5. **A run that ends early:** the levels beaten count for good / nothing counts until the boss falls.
6. **Leaving the game mid-run (a disconnect):** the run is kept for an hour and resumes on the level it was on / it
   is lost, like backing out.
7. **Pay:** today's wave pay for the same number, and a card chest at each boss / new numbers.
8. **Stars:** win, nobody knocked out, S or better / by rating alone (B, A, S).
9. **Region 1 for a new player:** softer, so Good presses and Good dodges finish it / as the greybox is.
10. **Before the first Titan** (today it comes at the second boss): fight with three until then / the Professor lends
    his War Elephant for regions 1 and 2.
11. **The unlock ladder:** as listed / everything from the start.
12. **The intro's three battles:** as planned / two battles (presses and cards, then dodges and RUMBLE!).
13. **Your first cards:** nine starter cards with the starter eggs / none until the first boss's chest.

## Not built

Everything under "The plan" except the regions' data: the tricks, strength by battle number, pay, stars, saving a run
or its progress, the unlock ladder, the War Map opening a Rumble stage, the intro, the Pierce card, models for the
Banner Lord and the Warlord. Nothing here was run in Roblox Studio: the Region button and the later regions' line-ups
(dragons and golems among three) have not been seen.
