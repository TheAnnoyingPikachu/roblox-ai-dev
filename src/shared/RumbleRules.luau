--!strict
-- Pure rules of Rumble Turns (decisions 0161, 0163, 0164): the turn-based team battle SHANNON set out on the
-- Workboard's Gameplay tab (2026-12-05). Each turn the player plans every standing animal: an attack or Guard,
-- and on top an item and one card, may sell one card for stamina, then presses every move's presses as one
-- chain. The acts play in team order (1, 2, 3, then the Titan). Each animal's item takes effect first (no
-- presses), then its move; the items and moves go in team order, then the cards in team order as finishers
-- (decision 0164), each firing when the team's chain so far has reached its stars' number (3, 6, 9), then the
-- combos. A card's own shuffled presses decide how hard it hits; a card whose number is not reached is wasted,
-- and one that comes up with no foe left stays in the hand, its stamina back. Then the Legion attacks, one
-- dodge a hit. A stage is ten levels of waves; the hand, the points, RUMBLE!'s charge and health carry from level
-- to level, and a loss starts the stage again. Decision 0165: the score gauge rates each set (a turn's attacks)
-- from nothing; the points add up to an overall rating at a level's end, and RUMBLE! charges from them.
-- The server keeps a battle, judges every press itself from its timestamp (`judging`, `open`, `input`, `finish`:
-- decision 0168, batch 3) and calls `resolve` and `dodge` with the grades it worked out; the client calls
-- `check`, `presses`, `combos`, `reach` and `best` to draw the plan, and the same judging to show a grade at once.
-- Deterministic from `seed` (and `keys`, the press patterns' own seed). Every number is a draft.
-- Decision 0167: `new` takes options. A campaign battle sizes its foes by the battle's number, not by the team
-- (`sized`), fields the cards the player owns, may be `locked` (no sale, items or combos before the first boss), keeps
-- each won level's stars and a snapshot of each level's start to resume from; the intro's battles are scripted
-- (`Script`). Decision 0177: every version of an animal has a trait (`TRAIT_OF`), and from region 2 on some of the
-- Legion have an enemy type that asks for its own answer (`TACTICS`); a scripted battle has neither.

local BattleRules = require("./BattleRules")
local LevelRules = require("./LevelRules")
local StationConfig = require("./StationConfig")
local StationRules = require("./StationRules")

local RumbleRules = {}

type Owned = StationRules.Owned
export type Grade = string -- "perfect" | "great" | "good" | "miss"
export type Card = { id: number, suit: string, stars: number, move: string? } -- a move card: suit "move", stars 1
export type Move = {
	name: string,
	weight: number,
	cost: number, -- stamina
	all: boolean?,
	heal: boolean?,
	finish: boolean?,
	exposed: boolean?,
	brace: boolean?,
	taunt: boolean?,
	hex: boolean?,
	refund: boolean?,
}
export type Unit = {
	name: string,
	s: string,
	v: string?,
	coat: string?,
	role: string, -- "attack" | "defense" | "utility" | "titan"
	hp: number,
	maxHp: number,
	dmg: number,
	def: number,
	wide: number, -- Speed: its dodge windows times this
	mana: number, -- Mana: its cards' damage times this
	guard: boolean?,
	-- this turn's, from its move: takes more (Savage Rush), takes less (Ram), draws the hits (Bulwark Slam)
	exposed: boolean?,
	brace: boolean?,
	taunt: boolean?,
	roared: boolean?, -- the Titan roared this turn, so it is `tired` in the next: no Roar then
	tired: boolean?,
	spectral: boolean?, -- the Spectral coat: once a level a hit that would knock it out leaves 1 health (`spared`)
	spared: boolean?,
	charged: boolean?, -- a coat that "starts charged" (Galaxy): CHARGED_STAMINA more stamina as a level begins
	trait: string?, -- of TRAITS (none in a scripted battle)
}
export type Hit = { name: string, kind: string, hits: number, mult: number } -- kind "dir" or "stop"
export type Foe = {
	id: string,
	name: string,
	hp: number,
	maxHp: number,
	dmg: number,
	attack: Hit,
	card: Hit?, -- an elite's or a boss's card, shown face up while the player plans
	boss: boolean?,
	elite: boolean?,
	target: number, -- the animal it attacks this turn (shown with an arrow)
	next: Hit, -- what it does this turn
	hexed: boolean?, -- Hex Bolt's mark, for the turn
	tactic: string?, -- its enemy type, of TACTICS
}
export type Press = { kind: string, keys: { string }? } -- "tap" | "stop" | "combo" | "mash" | "dir"
export type Act = {
	unit: number,
	kind: string, -- "move" | "guard"
	move: number?,
	target: number?,
	item: number?, -- a slot of `items`, used before the move or Guard
	ally: number?, -- the item's animal, for the Revive Feather and the Acacia Pods
	card: number?, -- a card's id in the hand
}
export type Plan = { acts: { Act }, sell: number?, rumble: boolean? }
export type Segment = { unit: number, kind: string, presses: { Press }, need: number?, card: Card?, extra: number? }
export type Strike = { foe: number, dmg: number, ko: boolean? }
export type Dodge = { foe: number, unit: number, press: Press, dmg: number, name: string, rush: boolean? }
export type Event = { [string]: any }
-- A level's start, small and plain enough for a save (decision 0167 H): `hp` is each animal's health share, `hand`
-- the kinds of the cards held (CARD_KINDS), `stars` those of each level won so far this run.
export type Snapshot = {
	stage: number,
	level: number,
	seed: number,
	hp: { number },
	hand: { string },
	points: number,
	sets: number,
	charge: number,
	stars: { number },
	retry: boolean?, -- the run is on its second go at the boss's level: the next loss ends it (decision 0168, batch 4)
}
-- A scripted battle, the intro's (decision 0167 J): one wave of `foes` (ids, "!" before an elite's, "*" before a
-- boss's) sized from the team, and when it falls the battle is "cleared". Nothing else in it is drawn by chance but
-- who each foe attacks and the keys of the presses.
export type Script = {
	foes: { string },
	hand: { string }, -- the hand, as kinds; it is the whole deck
	charge: number?, -- RUMBLE!'s charge at the start
	-- from this turn on RUMBLE! is ready whatever was scored, and never before it; until then no foe falls (a hit
	-- leaves its last point of health), so the battle lasts until RUMBLE! is taught however well it is played
	ready: number?,
	immortal: boolean?, -- no hit takes an animal's last point of health
	block: boolean?, -- no dodge phase: the team blocks every hit by itself (a Great each, marked `auto`)
	health: number?, -- the Professor's blessing: the team's health times this (the foes are sized without it)
	hp: number?, -- the foes' health times this
	dmg: number?, -- the foes' hits times this
	floor: number?, -- a Miss press of a move still pays this share of its damage (it adds nothing to the chain)
}
-- The daily bounty's battle (decision 0174): the one level `level` of the stage, then "cleared", under `twist` (one
-- of TWISTS). `day` is the UTC day it is the bounty of.
export type Bounty = { day: number, level: number, twist: string }
-- What `new` may be given (decision 0167). Nothing: the admin test, stage 1.
export type Options = {
	stage: number?, -- which of STAGES (1 when not given, the last when past it)
	campaign: boolean?, -- foes sized by the battle's number (`sized`); else from the team, as the admin test does
	deck: { string }?, -- the kinds of the cards the player owns (CARD_KINDS); else the test deck
	locked: boolean?, -- no sale, no item, no combo (`check` says "locked"), before the first boss has fallen
	resume: Snapshot?, -- begin at this level's start instead of the stage's; its stage is the battle's
	scripted: Script?,
	bounty: Bounty?,
	tower: boolean?, -- the weekly tower (decision 0179): from this stage on, one stage after another, to the last boss
}
export type Battle = {
	seed: number, -- the server's alone (`public` leaves it out): who each foe attacks, the deals, the offers, the waves
	keys: number, -- the press patterns' seed (a combo's arrows, a card's press kinds): the client draws them too
	stage: number, -- which of STAGES (decision 0166)
	campaign: boolean?, -- foes sized by the battle's number (decision 0167 C)
	locked: boolean?, -- no sale, no item, no combo: the HUD hides them (decision 0167 E)
	scripted: Script?, -- a scripted battle (decision 0167 J)
	bounty: Bounty?, -- the daily bounty's battle (decision 0174)
	tower: boolean?, -- the weekly tower's (decision 0179)
	base: { hp: number, dmg: number }, -- the team's average health and damage: what its foes are sized from
	fell: boolean, -- an animal was knocked out in the level being played (decision 0167 G)
	stars: { number }, -- the stars of each level won this run, by level
	retry: boolean?, -- a resumed run's (`Snapshot.retry`): `began` carries it on
	began: Snapshot, -- the level being played as it began
	level: number,
	wave: number,
	waves: { { string } }, -- this level's waves: foe ids, "!" before an elite's, "*" before the boss
	turn: number,
	roar: number?, -- this turn's Roar: the share it takes off the Legion's hits (nil: none)
	phase: string, -- "plan" | "dodge" | "pick" | "lost" | "cleared"
	team: { Unit },
	foes: { Foe },
	deck: { Card },
	hand: { Card },
	stamina: number,
	cap: number,
	gain: number, -- stamina in at each turn's start: STAMINA_TURN and what the team's Stamina adds
	guardBack: number, -- stamina a Guard brings back: GUARD_BACK and what the team's Stamina adds
	set: number, -- this set's points (the turn's attacks): what the gauge rates, from 0 each turn (decision 0165)
	points: number, -- every point of the stage so far: the overall rating's
	sets: number, -- sets played this stage
	mark: { points: number, sets: number }, -- `points` and `sets` as this level began
	rumble: number, -- RUMBLE!'s charge: the points since the last RUMBLE!, less what hits let through cost
	drums: number, -- the charge a stage starts with: the War Drums' (`headStart`)
	items: { { id: string, left: number } },
	smoke: boolean, -- Smoke Gourd: wider dodges this turn
	sold: boolean, -- a card sold this turn
	dodges: { Dodge },
	offer: { Card },
	streak: number, -- Perfect presses in a row, this level (decision 0173)
	pays: { number }, -- every press's pay this level, for its grade
	start: { Unit }, -- the team as the stage began, for a restart
}

-- Grades (gp_grades: the play-by-play's) and their windows in ms (gp_windows: wide). What each pays is close
-- together (decision 0188): levels decide a fight more than a press does.
RumbleRules.PAY = { perfect = 1, great = 0.92, good = 0.85, miss = 0.4 } :: { [string]: number }
RumbleRules.WINDOW = { perfect = 80, great = 160, good = 280 }
RumbleRules.MASH_SECONDS, RumbleRules.MASH = 2, { perfect = 14, great = 10, good = 6 }
RumbleRules.COMBO_SECONDS = { perfect = 1.4, great = 1.9, good = 2.5 } -- three keys in order, a wrong one is a Miss
RumbleRules.KEYS = { "up", "left", "down", "right" }
-- When a timed press's mark comes, seconds after its ring opens: a Tap and a dodge's arrow, a Stop and BLOCK!.
RumbleRules.MARK = { tap = 0.65, stop = 0.8 }
-- The server's judging of the presses (decision 0168, batch 3; every time in seconds):
-- `gap`: the least time from one ring's end to the next ring's start. The HUD shows a grade for 0.15 s, so an honest
-- client has 0.1 s to spare: a press the server took to be that much later than it was does not move the next ring.
-- `early`: a timed ring drops a press in its first moment, so a hand still mashing the ring before does not score a
-- Miss on it (QA sweep, RUM-6); never more than the time before its Good window opens.
-- `jitter` and `lag`: how far back from its arrival a press's own timestamp is believed (`believed`): half the
-- player's measured round trip plus `jitter`, and never more than `lag`.
RumbleRules.TIMING = { gap = 0.05, early = 0.3, jitter = 0.15, lag = 0.36 }

-- Cards (gp_numbers, gp_stam_costs, gp_sell_value, gp_power): the chain each needs, its stamina, what selling
-- it gives back, and its damage as times the animal's own 4-press move.
RumbleRules.CHAIN = { 3, 6, 9 }
RumbleRules.COST = { 2, 4, 6 }
RumbleRules.SELL = { 1, 2, 3 }
RumbleRules.POWER = { 2, 3.5, 6 }
RumbleRules.SUITS = { "attack", "defense", "utility" }
RumbleRules.POWER_FLOOR = 0.3 -- a card that fired with every press missed still hits this hard
-- The test deck (gp_starter's three ★ of each suit is the game's; this one lets every star be tried).
RumbleRules.DECK = { 1, 1, 2, 3 } -- the stars of each suit's cards
RumbleRules.HAND_START, RumbleRules.OFFER, RumbleRules.PICKS = 4, 4, 2 -- gp_hand

-- Stamina (gp_stam_pool, gp_stam_flow; decision 0168, "Moves cost stamina"): one team pool that moves and cards
-- both spend, +2 a turn, kept up to CAP and one more room for every STAMINA_ROOM of the team's Stamina stat, with
-- no limit (SHANNON, 2026-12-13: the stat decides the pool). Each level starts with a third of the pool, STAMINA_START at
-- least. Rest (and the Titan's Guard) brings back GUARD_BACK, and one more for every GUARD_ROOM of the stat. A scripted battle starts
-- full, with SCRIPT_ROOM of extra room, so no lesson's choice is ever out of reach.
RumbleRules.STAMINA_START, RumbleRules.STAMINA_TURN, RumbleRules.CAP = 4, 2, 8
RumbleRules.STAMINA_ROOM, RumbleRules.SCRIPT_ROOM = 100, 6
RumbleRules.GUARD_BACK, RumbleRules.GUARD_ROOM = 2, 250
-- Every STREAK-th Perfect press in a row brings 1 stamina back; a Perfect block on Guard throws REFLECT times the
-- hit back; the pick after a level may be a heal of BOON_HEAL health instead of cards (decisions 0173 and 0186).
RumbleRules.STREAK, RumbleRules.REFLECT, RumbleRules.BOON_HEAL = 3, 2, 0.2
-- A turn's planning clock (decision 0186): when it runs out the team misses its turn (`skip`). The server keeps it.
RumbleRules.TURN_SECONDS = 120
-- Each animal level (StationRules.animalLevel) is this much more hit and health here, on top of its stats: a stat
-- level buys less and less, so without it most of the training changed nothing in a battle (decision 0188).
RumbleRules.LEVEL_BONUS = 0.02
-- The animal level each region asks for, as the War Map says it: what a team of rare animals pressing Great clears
-- it at (the spec holds the foes to it). Region 2's is a new player's commons, before the first Titan.
RumbleRules.NEEDS = { 0, 4, 8, 12, 16, 20, 25, 30, 36, 42 }
-- The Guard order by class (decision 0186, SHANNON): an Attack animal parries (a Great or Perfect press on a hit
-- takes nothing and hits back; anything less takes it nearly in full), a Defence animal takes less and draws the
-- hits to itself, a Utility animal rests for stamina. A Titan roars instead (below).
RumbleRules.GUARD = { attack = "Parry", defense = "Guard", utility = "Rest", titan = "Roar" } :: { [string]: string }
-- The Titan's Roar (decisions 0186 and 0188): ROAR_COST stamina and one mash press, and it still Stomps with that
-- press. Anything but a Miss, and for that turn the team's hits are times ROAR_HIT and the Legion's are cut by
-- ROAR_CUT for the press's grade. Not two turns running.
RumbleRules.ROAR_HIT, RumbleRules.ROAR_COST = 1.1, 2
RumbleRules.ROAR_CUT = { perfect = 0.3, great = 0.25, good = 0.15 } :: { [string]: number }
-- The Stamina stat also brings stamina in faster (QA sweep, ECO-12: the room was full at a summed Stamina of 400,
-- which a team at stat level 10 has, and every Swim Pool level after that did nothing): one more a turn for every
-- STAMINA_GAIN of the team's Stamina, GAIN_MAX at most. A team with a Titan has 600 at about level 25 and 1,200
-- at about level 100, in its stars. A scripted battle keeps +2: the intro's lessons count its stamina.
RumbleRules.STAMINA_GAIN, RumbleRules.GAIN_MAX = 600, 2
-- What three things bought for the wave fights do here (QA sweep, ECO-11; drafts). The War Drums: a stage starts
-- with DRUMS points of RUMBLE!'s charge for each percent of the upgrade over 100 (`headStart`: 5 to 25 of the 100
-- it needs). A coat that "starts charged" (Galaxy): CHARGED_STAMINA more stamina as each level begins, for each
-- animal in one, never past the cap. The Spectral coat is in `dodge`.
RumbleRules.DRUMS, RumbleRules.CHARGED_STAMINA = 0.5, 1

-- Points (gp_rumble_*): scored most by cards. FULL is the charge RUMBLE! needs.
RumbleRules.FULL = 100
RumbleRules.FILL = { card = { 10, 16, 22 }, perfect = 2, great = 1, combo = 6, ko = 2, dodge = 3 }
-- the team's damage x RUMBLE_MULT on every foe, up to x2 by mashing: full at the mash that already scores Perfect
-- (QA sweep, RUM-22: it was 30, more than one button gives in two seconds)
RumbleRules.RUMBLE_MULT, RumbleRules.RUMBLE_MASH = 1.5, RumbleRules.MASH.perfect
-- Decision 0165 (SHANNON, 2026-12-07: "the rating is for each set of 4 attacks you do not your overall score, but
-- at the end give an overall score based on your points"): a set's points rate it, D to ZZZ (ten ranks, decision
-- 0164), each set from nothing. A Miss press takes `miss` of the set's points off; a hit let through in the dodges
-- takes `hit` of RUMBLE!'s charge (a Good dodge half of it).
RumbleRules.LOSE = { miss = 0.07, hit = 0.12 }
RumbleRules.TOP = 120
RumbleRules.RANKS = {
	{ name = "D", at = 0 },
	{ name = "C", at = 6 },
	{ name = "B", at = 12 },
	{ name = "A", at = 20 },
	{ name = "S", at = 30 },
	{ name = "SS", at = 42 },
	{ name = "SSS", at = 56 },
	{ name = "Z", at = 74 },
	{ name = "ZZ", at = 96 },
	{ name = "ZZZ", at = 120 },
} :: { { name: string, at: number } }
-- RUMBLE! (SHANNON, 2026-12-07: it unlocks from the running points): ready at FULL charge, and a charge kept
-- past it makes RUMBLE! stronger by `power`; at the last the standing Titan joins with its ★★★. The steps ask the
-- points decision 0164's slower meter did (S 100, SS 128 ... ZZZ 500).
RumbleRules.CHARGE = {
	{ at = 100, power = 1 },
	{ at = 130, power = 1.3 },
	{ at = 165, power = 1.6 },
	{ at = 250, power = 2.2 },
	{ at = 365, power = 2.6 },
	{ at = 500, power = 3, titan = true },
} :: { { at: number, power: number, titan: boolean? } }
RumbleRules.S_TIER = 5 -- S: the gauge's last named block, and the first limit break
-- The rank a level's third star asks for: S, and A in the first STAR_EASY regions, where no item or RUMBLE! helps
-- and S took every press Perfect (QA sweep, ECO-14).
RumbleRules.STAR_EASY = 2
function RumbleRules.starTier(stage: number): number
	return if stage <= RumbleRules.STAR_EASY then RumbleRules.S_TIER - 1 else RumbleRules.S_TIER
end
-- RUMBLE!'s charge at a stage's start for War Drums at `charge` percent (StationProgress.value's, 100 with none).
function RumbleRules.headStart(charge: number): number
	return math.max(0, charge - 100) * RumbleRules.DRUMS
end

-- Combos (gp_combo_*; SHANNON: for now the same stars on two or more animals): after all the cards, a joint
-- hit on every foe, COMBO_SHARE of the fired cards' damage for each card in it; three or more and the Titan
-- joins with its own power attack (SHANNON's gp_titan note).
RumbleRules.COMBO_SHARE = 0.2

-- Each class's moves (gp_moveset: one set a class; gp_weight: up to 4 presses). A move's presses are its
-- class's press (gp_qtes: attack Tap, defence Stop, utility Combo, the Titan Mash; never the same two).
-- `cost`: the stamina it takes (decision 0168, "Moves cost stamina": the owner, 2026-12-13): the free one is small,
-- the rest buy more damage or a tradeoff. `finish`: FINISH times on a foe under half health. `exposed`: its animal
-- takes EXPOSED times this turn; `brace`: BRACE times. `taunt`: the Legion's hits come to it. `hex`: every hit on its
-- foe this turn does HEX times, if any of its presses lands. `refund`: 1 stamina back when no press misses.
RumbleRules.MOVES = {
	attack = {
		{ name = "Swipe", weight = 1, cost = 0 },
		{ name = "Pounce", weight = 2, cost = 1 },
		{ name = "Maul", weight = 3, cost = 2, finish = true },
		{ name = "Savage Rush", weight = 4, cost = 4, exposed = true },
	},
	defense = {
		{ name = "Shove", weight = 1, cost = 0 },
		{ name = "Ram", weight = 2, cost = 1, brace = true },
		{ name = "Bulwark Slam", weight = 3, cost = 2, taunt = true },
		{ name = "Quake", weight = 4, cost = 4, all = true },
	},
	utility = {
		{ name = "Peck", weight = 1, cost = 0, refund = true },
		{ name = "Hex Bolt", weight = 2, cost = 1, hex = true },
		{ name = "Mend", weight = 3, cost = 2, heal = true },
		{ name = "Storm", weight = 4, cost = 4, all = true },
	},
	titan = {
		{ name = "Stomp", weight = 1, cost = 0 },
		{ name = "Tusk Toss", weight = 2, cost = 1 },
		{ name = "Trample", weight = 3, cost = 2 },
		{ name = "Earthshaker", weight = 4, cost = 4, all = true },
	},
} :: { [string]: { Move } }
-- The daily bounty's twists (decision 0174): the foes' health (`hp`) or hits (`dmg`) times this, or the stamina that
-- comes back a turn (`gain`).
RumbleRules.TWISTS = {
	iron = { name = "Iron Legion", about = "Enemies have half again as much health", hp = 1.5 },
	fury = { name = "Fury", about = "Enemies hit 40% harder", dmg = 1.4 },
	drought = { name = "Drought", about = "Only 1 stamina comes back a turn", gain = 1 },
} :: { [string]: { name: string, about: string, hp: number?, dmg: number?, gain: number? } }
RumbleRules.FINISH, RumbleRules.EXPOSED, RumbleRules.BRACE, RumbleRules.HEX = 1.5, 1.5, 0.75, 1.25

-- Traits (decision 0177): one for every version of every animal, read from its species or variant, never saved.
-- `HUNTER`, `AMBUSH` and `BREAKER` multiply what its moves and cards deal (not a combo's or RUMBLE!'s joint hit).
-- Small on purpose: the wall of regions 8 to 10 (ECO-2) moves with the team's strength.
RumbleRules.HUNTER, RumbleRules.AMBUSH, RumbleRules.BREAKER = 1.15, 1.1, 1.1
RumbleRules.HIDE, RumbleRules.NIMBLE = 0.92, 1.2
RumbleRules.THORNS, RumbleRules.WIND, RumbleRules.LEECH = 0.2, 0.02, 0.08 -- THORNS: times the animal's damage
local function pct(share: number): number
	return math.floor(share * 100 + 0.5)
end
RumbleRules.TRAITS = {
	hunter = { name = "Hunter", about = `Hits enemies under half health {pct(RumbleRules.HUNTER - 1)}% harder` },
	ambusher = { name = "Ambusher", about = `Hits enemies at full health {pct(RumbleRules.AMBUSH - 1)}% harder` },
	breaker = {
		name = "Breaker",
		about = `Goes through armour, and hits ELITE and BOSS enemies {pct(RumbleRules.BREAKER - 1)}% harder`,
	},
	hide = { name = "Thick Hide", about = `Takes {pct(1 - RumbleRules.HIDE)}% less damage` },
	nimble = { name = "Nimble", about = `Its dodges are {pct(RumbleRules.NIMBLE - 1)}% easier to time` },
	thorns = { name = "Thorns", about = "When a hit hurts it, it hits back" },
	wind = { name = "Second Wind", about = `Gets back {pct(RumbleRules.WIND)}% of its health after each turn` },
	leech = { name = "Life Drain", about = `Heals itself by {pct(RumbleRules.LEECH)}% of the damage its moves deal` },
} :: { [string]: { name: string, about: string } }
-- By species id (its plain version) and variant id (a spec checks that none is missing). A Titan never heals
-- itself (Second Wind, Life Drain): its health is so large that it outlasted whole waves alone.
RumbleRules.TRAIT_OF = {
	jackal = "hunter",
	pharaoh_jackal = "wind",
	sphinx_jackal = "breaker",
	odin_jackal = "ambusher",
	zeus_jackal = "thorns",
	tortoise = "thorns",
	gemshell_tortoise = "hide",
	island_tortoise = "wind",
	woodland_tortoise = "leech",
	mesa_tortoise = "breaker",
	sahara_tortoise = "ambusher",
	meerkat = "nimble",
	storm_meerkat = "ambusher",
	star_meerkat = "hunter",
	blackhole_meerkat = "leech",
	cheetah = "nimble",
	lightning_cheetah = "ambusher",
	fire_cheetah = "hunter",
	hurricane_cheetah = "breaker",
	rhino = "breaker",
	lava_rhino = "thorns",
	crystal_rhino = "hide",
	earth_rhino = "wind",
	sahara_rhino = "hunter",
	dino_rhino = "ambusher",
	flamingo = "wind",
	phoenix_flamingo = "leech",
	peacock_flamingo = "nimble",
	thunderbird_flamingo = "breaker",
	frost_flamingo = "hide",
	lion = "hunter",
	sun_lion = "leech",
	shadow_lion = "ambusher",
	moon_lion = "nimble",
	sahara_lion = "breaker",
	dino_lion = "thorns",
	giraffe = "wind",
	diamond_giraffe = "hide",
	acacia_giraffe = "leech",
	amber_giraffe = "thorns",
	elephant = "breaker",
	frost_elephant = "hide",
	war_elephant = "hunter",
	dino_elephant = "thorns",
	sahara_elephant = "ambusher",
} :: { [string]: string }

function RumbleRules.traitOf(s: string, v: string?): string?
	return RumbleRules.TRAIT_OF[v or s] or RumbleRules.TRAIT_OF[s]
end

-- Enemy types (decision 0177), each asking for its own answer. `from`: the first battle number (`number`) they show
-- in, so region 1 has none and they come one at a time. A boss never has one. `rgb`: the colour of its mark.
export type Tactic = { name: string, about: string, from: number, rgb: { number } }
RumbleRules.TACTICS = {
	charger = {
		name = "CHARGER",
		about = "Winds up, then charges. Bait it with a Defender's Guard, Parry it, or knock it out first.",
		from = 3,
		rgb = { 255, 140, 40 },
	},
	armoured = {
		name = "ARMOURED",
		about = "1 and 2 box moves do half. Use 3 or 4 boxes, a ★ card or Hex Bolt.",
		from = 5,
		rgb = { 150, 185, 225 },
	},
	healer = {
		name = "HEALER",
		about = "Heals a hurt enemy after your turn. Knock it out first.",
		from = 7,
		rgb = { 90, 220, 110 },
	},
} :: { [string]: Tactic }
RumbleRules.TACTIC_OF = {
	cavalry = "charger",
	cavalry_commander = "charger",
	heavy_knight = "armoured",
	shieldbearer = "armoured",
	shieldbearer_commander = "armoured",
	siege_golem = "armoured",
	battle_priest = "healer",
} :: { [string]: string }
RumbleRules.ARMOUR = 0.5 -- what a move of ARMOUR_BOXES boxes or fewer does to an armoured foe
RumbleRules.ARMOUR_BOXES = 2
RumbleRules.FOE_HEAL = 0.4 -- a healer's heal, times its own full health; one heal a turn, however many healers
-- A charger's two turns: it winds up (no hit), then rushes the animal it marked. A Guard takes RUSH_GUARD of it.
RumbleRules.WINDUP = { name = "Winding up", kind = "dir", hits = 0, mult = 0 } :: Hit
RumbleRules.RUSH = { name = "Full Charge", kind = "stop", hits = 1, mult = 2.6 } :: Hit
RumbleRules.RUSH_GUARD = 0.25
RumbleRules.PRESS = { attack = "tap", defense = "stop", utility = "combo", titan = "mash" } :: { [string]: string }
-- A move's damage in its animal's damage, by its weight (1 to 4 presses), and what a card and the Titan joining
-- are times. Moves cost stamina (decision 0168), so the free one is most of a team's damage and hits hard enough
-- on its own; the dearer ones add to it.
RumbleRules.MOVE_DAMAGE, RumbleRules.CARD_BASE = { 1.8, 2.8, 3.5, 4.7 }, 3.12
RumbleRules.ALL_SHARE = 0.5 -- a move on every foe hits each this hard
RumbleRules.MEND_SHARE = 0.3 -- of the healed animal's full health, times the presses' pay (decision 0188)

-- Move cards (decision 0163): they ride in an act's card slot in place of a power card, change what the move does
-- and add `extra` presses of the class's press to it. Pierce and Swap Coat wait for guarding foes and elements.
RumbleRules.MOVE_CARDS = {
	sweep = { name = "Sweep", cost = 2, extra = 1, about = "Hits every enemy" },
	double = { name = "Double", cost = 2, extra = 2, about = "The move hits twice" },
	drain = { name = "Drain", cost = 1, extra = 1, about = "Heals your team by half the damage dealt" },
} :: { [string]: { name: string, cost: number, extra: number, about: string } }
RumbleRules.MOVE_DECK = { "sweep", "double", "drain" }
RumbleRules.DRAIN_SHARE = 0.5

-- A card's kind, as a save counts the cards a player owns (decision 0167 F): its suit's letter and its stars ("a1"
-- to "u3"), or a move card's id.
RumbleRules.CARD_KINDS = {} :: { string }
local OF_KIND: { [string]: { suit: string, stars: number, move: string? } } = {}
local TEST_DECK: { string } = {}
for _, suit in RumbleRules.SUITS do
	for stars = 1, #RumbleRules.CHAIN do
		local kind = string.sub(suit, 1, 1) .. stars
		table.insert(RumbleRules.CARD_KINDS, kind)
		OF_KIND[kind] = { suit = suit, stars = stars }
	end
	for _, stars in RumbleRules.DECK do
		table.insert(TEST_DECK, string.sub(suit, 1, 1) .. stars)
	end
end
for _, move in RumbleRules.MOVE_DECK do
	table.insert(RumbleRules.CARD_KINDS, move)
	table.insert(TEST_DECK, move)
	OF_KIND[move] = { suit = "move", stars = 1, move = move }
end
function RumbleRules.kindOf(c: Card): string
	return c.move or (string.sub(c.suit, 1, 1) .. c.stars)
end
-- A card of kind `kind` (in no deck: its id is 0), for showing a chest's cards; nil for an unknown kind.
function RumbleRules.ofKind(kind: string): Card?
	local of = OF_KIND[kind]
	return if of then { id = 0, suit = of.suit, stars = of.stars, move = of.move } else nil
end

-- Items (gp_item_*): two slots filled before a stage, one use each a level; an animal uses one on top of its
-- attack or Guard, before it (decision 0164: "Yes, all three").
RumbleRules.ITEMS = {
	feather = { name = "Revive Feather", about = "A fallen animal gets back up at half health" },
	pods = { name = "Acacia Pods", about = "Heals an animal by 30% of its health" },
	gourd = { name = "Smoke Gourd", about = "Wider dodge windows on the Legion's turn" },
	horn = { name = "War Horn", about = "This turn's cards need 2 fewer in the chain" },
} :: { [string]: { name: string, about: string } }
RumbleRules.HEAL_PODS, RumbleRules.HORN, RumbleRules.SMOKE = 0.3, 2, 1.5
RumbleRules.FLOOR = 0.25 -- gp_hp: each level of a stage starts every animal on at least this share

-- Dodges (gp_dodge_grades): what each grade lets through, and a Perfect's hit back (x the animal's damage).
-- No grade lets nothing through (decision 0188; QA sweep, ECO-2: a player who dodged Great cleared all ten regions
-- with untrained commons). A Great still costs RUMBLE!'s charge nothing.
RumbleRules.LET = { perfect = 0.2, great = 0.3, good = 0.4, miss = 1 } :: { [string]: number }
RumbleRules.HIT_BACK, RumbleRules.GUARD_CUT = 0.5, 0.5
-- A Legion's turn whose every hit would take no more than this share of its animal's health is not dodged: the hits
-- land by themselves, each as a Good dodge lets it (`slight`; QA sweep, PLAY-32: half of each turn was dodging hits
-- of 1 or 2 damage). At 0.05 a starter team dodges nothing in region 1's levels 1 to 3 and about half its turns
-- after; at the boss and in region 2 nearly every turn is still dodged.
RumbleRules.SLIGHT = 0.05

-- The Legion (gp_foes: ten levels, two waves of 3 to 6 at first, a few waves of three and a boss at the end).
-- A foe is sized from the team: its health is HITS of the team's average damage, a hit SHARE of its average
-- health, both growing a level, times its kind's numbers.
RumbleRules.LEVELS = 10
RumbleRules.HITS, RumbleRules.HITS_LEVEL = 3, 0.35
RumbleRules.SHARE, RumbleRules.SHARE_LEVEL = 0.1, 0.012
RumbleRules.ELITE, RumbleRules.BOSS = { hp = 1.5, dmg = 1.2 }, { hp = 3.5, dmg = 1.5 }
RumbleRules.KINDS = {
	knight = { hp = 1, dmg = 1, attack = { name = "Slash", kind = "dir", hits = 1, mult = 1 } },
	archer = { hp = 0.7, dmg = 0.6, attack = { name = "Volley", kind = "dir", hits = 3, mult = 0.6 } },
	mage = { hp = 0.8, dmg = 0.9, attack = { name = "Hex Bolt", kind = "dir", hits = 2, mult = 0.7 } },
	ogre = { hp = 1.5, dmg = 1.4, attack = { name = "Smash", kind = "stop", hits = 1, mult = 1.3 } },
	cavalry = { hp = 1.1, dmg = 1.1, attack = { name = "Charge", kind = "dir", hits = 1, mult = 1.2 } },
	golem = { hp = 2, dmg = 1.3, attack = { name = "Crush", kind = "stop", hits = 1, mult = 1.4 } },
	dragon = { hp = 1.6, dmg = 1.2, attack = { name = "Claw", kind = "dir", hits = 2, mult = 0.8 } },
} :: { [string]: { hp: number, dmg: number, attack: Hit } }
RumbleRules.CARD = { name = "Doom Slam", kind = "stop", hits = 2, mult = 1.6 } :: Hit -- an elite's or boss's card
RumbleRules.CARD_EVERY = 2 -- it plays it every second turn
-- The campaign (decision 0166): ten stages, a region of the War Map each (LevelRules.STAGE_NAMES names them), every
-- one ten levels of WAVES. `pools`: the foes of its levels 1 to 3, 4 to 6 and 7 to 10 (the last one given serves the
-- rest). `elites`: who leads the last wave of levels 4 to 9, else a foe of the pool does. `boss` ends level 10
-- (decision 0167 B: nine bosses, so the Ogre Commander leads regions 5 and 8). `ease`: its foes' health and hits
-- times this (decision 0167 D: regions 1 to 3 are softer). `campaign`: times this as well, in a campaign battle only
-- (decision 0188: what makes each region ask for the animal level in NEEDS; the spec holds them there. Regions 1 and
-- 2 are a new player's, three animals and no Titan yet, so they are hardly raised). The admin
-- test sizes foes from the team, so it is left as it was. Each region's trick (decision 0166) is not built.
export type Stage = { pools: { { string } }, elites: { string }?, boss: string, ease: number?, campaign: number? }
RumbleRules.STAGES = {
	{ -- 1 The Vanguard
		-- levels 1 to 3, 4 to 6 and 7 to 10: each special enemy arrives one at a time (INTRODUCES)
		pools = {
			{ "shadow_knight", "shadow_archer", "heavy_knight" },
			{ "shadow_knight", "shadow_archer", "heavy_knight", "cavalry" },
			{ "shadow_knight", "shadow_archer", "heavy_knight", "cavalry", "battle_priest" },
		},
		boss = "ogre_enforcer",
		ease = 0.5, -- set with a bot (decision 0167, Built): a trio at an even match pressing Good clears it 18 of 20
	},
	{ -- 2 The Charge
		pools = {
			{ "shadow_knight", "shadow_archer", "cavalry" },
			{ "cavalry", "berserker", "shadow_archer" },
			{ "cavalry", "berserker", "shadow_archer", "heavy_knight" },
		},
		boss = "cavalry_commander",
		campaign = 1.25,
		ease = 0.55, -- the highest at which three trios pressing Good clear it 12 of 20 (decision 0167, Built)
	},
	{ -- 3 The Siege
		pools = {
			{ "shadow_knight", "shieldbearer", "shadow_archer" },
			{ "shieldbearer", "crossbow_troop", "berserker" },
			{ "shieldbearer", "crossbow_troop", "cavalry", "heavy_knight" },
		},
		boss = "dark_drake",
		campaign = 3.2,
		ease = 0.8, -- halfway from region 2's to full strength; measured with a team of four and a Titan
	},
	{ -- 4 The Dark Host
		pools = {
			{ "shadow_knight", "darkcaster", "battle_priest" },
			{ "darkcaster", "battle_priest", "shieldbearer", "berserker" },
			{ "darkcaster", "battle_priest", "crossbow_troop", "cavalry", "shieldbearer" },
		},
		boss = "necromancer",
		campaign = 3.05,
	},
	{ -- 5 The Black Banners
		pools = {
			{ "berserker", "shadow_archer", "battle_priest" },
			{ "berserker", "ogre_enforcer", "crossbow_troop", "battle_priest" },
			{ "ogre_enforcer", "cavalry", "darkcaster", "shieldbearer", "battle_priest" },
		},
		boss = "ogre_commander",
		campaign = 2.2,
	},
	{ -- 6 The Drake's Shadow
		pools = {
			{ "shadow_archer", "darkcaster", "berserker" },
			{ "darkcaster", "crossbow_troop", "cavalry", "ogre_enforcer" },
			{ "darkcaster", "crossbow_troop", "ogre_enforcer", "cavalry", "battle_priest" },
		},
		elites = { "dark_drake", "necromancer" },
		boss = "shadow_dragon",
		campaign = 2.4,
	},
	{ -- 7 The Iron Tide
		pools = {
			{ "heavy_knight", "shieldbearer", "crossbow_troop" },
			{ "heavy_knight", "shieldbearer", "crossbow_troop", "cavalry", "battle_priest" },
			{ "heavy_knight", "shieldbearer", "crossbow_troop", "cavalry", "darkcaster", "battle_priest" },
		},
		elites = { "cavalry_commander" },
		boss = "shieldbearer_commander",
		campaign = 2.65,
	},
	{ -- 8 The Ogre March
		pools = {
			{ "ogre_enforcer", "berserker", "shadow_archer" },
			{ "ogre_enforcer", "berserker", "crossbow_troop", "battle_priest" },
			{ "ogre_enforcer", "berserker", "cavalry", "darkcaster", "battle_priest" },
		},
		elites = { "ogre_enforcer", "necromancer" },
		boss = "ogre_commander",
		campaign = 1.75,
	},
	{ -- 9 The Golem Wall
		pools = {
			{ "heavy_knight", "shieldbearer", "darkcaster" },
			{ "shieldbearer", "ogre_enforcer", "crossbow_troop", "battle_priest" },
			{ "ogre_enforcer", "shieldbearer", "darkcaster", "cavalry", "battle_priest" },
		},
		elites = { "ogre_commander", "shieldbearer_commander" },
		boss = "siege_golem",
		campaign = 1.43,
	},
	{ -- 10 The Burning Fields
		pools = {
			{ "berserker", "cavalry", "darkcaster", "crossbow_troop" },
			{ "ogre_enforcer", "cavalry", "darkcaster", "shieldbearer", "battle_priest" },
			{ "ogre_enforcer", "cavalry", "crossbow_troop", "shieldbearer", "darkcaster", "battle_priest" },
		},
		elites = { "cavalry_commander", "shieldbearer_commander", "ogre_commander", "necromancer", "siege_golem" },
		boss = "ancient_alpha_dragon",
		campaign = 1.45,
		-- the same team at level 60 (0.45 until decision 0177: its traits made it stronger; the wall stays put)
	},
} :: { Stage }
-- Region 1's levels that bring a new enemy type in, so it is met for sure: the first foe of the first wave.
RumbleRules.INTRODUCES = { [3] = "cavalry", [5] = "heavy_knight", [7] = "battle_priest" }
RumbleRules.WAVES = { -- foes in each wave of each level
	{ 3, 3 },
	{ 3, 4 },
	{ 4, 4 },
	{ 4, 5 },
	{ 5, 5 },
	{ 5, 6 },
	{ 3, 3, 3 },
	{ 3, 3, 3 },
	{ 3, 3, 3, 3 },
	{ 3, 3, 0 }, -- 0: the boss and two of its guard
}
-- Strength by battle number (decision 0167 C): battle n = (stage - 1) x LEVELS + level is as strong as today's wave
-- n, so its foes are sized as for a team of three with that power (LevelRules.power against BattleRules.teamPower).
-- A team's power grows faster than its health and damage (Defence, Speed, Stamina and Mana are in it too), so an
-- animal of a team of power P has about SIZE.hp[1] x P ^ SIZE.hp[2] health and SIZE.dmg[1] x P ^ SIZE.dmg[2]
-- damage: fitted over the starter teams and trios of one of each class at every stat level (the spec checks it).
RumbleRules.SIZE = { hp = { 1.77, 0.57 }, dmg = { 0.2, 0.58 } }

-- The battle number of level `level` of stage `stage`: the wave of the same number's on the War Map.
function RumbleRules.number(stage: number, level: number): number
	return (stage - 1) * RumbleRules.LEVELS + level
end

-- A battle apart from the campaign (the daily bounty's, the weekly tower's): no run to keep, nothing banked a level.
function RumbleRules.aside(b: Battle): boolean
	return b.bounty ~= nil or b.tower == true
end

-- The average health and damage of an animal of a team as strong as battle `n`: what a campaign battle's foes are
-- sized from, whoever fights them.
function RumbleRules.sized(n: number): (number, number)
	local p, size = LevelRules.power(n), RumbleRules.SIZE
	return size.hp[1] * p ^ size.hp[2], size.dmg[1] * p ^ size.dmg[2]
end

-- How a campaign region looks for `team` (the fighters, the Titan among them), for the War Map's colour: "easy",
-- "even" or "hard". The team's summed damage and health (Defence counted as the health it saves, its animals' levels
-- in) against as many rare animals at the level the region asks for (NEEDS; three in regions 1 and 2, before the
-- first Titan, else all four): rarer animals read easier at the same
-- level. A region that asks for none is easy. It is a hint, not a gate.
RumbleRules.ODDS = { even = 0.93, easy = 1.15 }
RumbleRules.REFERENCE = { "lion", "rhino", "flamingo", "elephant" }
local function strength(team: { Owned }): number
	local ours, hits = 0, 0
	for _, a in team do
		local u = RumbleRules.unit(a)
		ours += u.maxHp * (1 + u.def / BattleRules.DEF_HALF)
		hits += u.dmg
	end
	return math.sqrt(hits * ours)
end

-- The team's animal level as the War Map says it: its fighters' levels averaged, rounded down.
function RumbleRules.teamLevel(team: { Owned }): number
	local sum = 0
	for _, a in team do
		sum += StationRules.animalLevel(a)
	end
	return sum // math.max(1, #team)
end

function RumbleRules.odds(team: { Owned }, stage: number): string
	local need = RumbleRules.NEEDS[stage]
	if #team == 0 then
		return "hard"
	elseif need == 0 then
		return "easy"
	end
	local rare = {}
	for k, s in RumbleRules.REFERENCE do
		if stage <= 2 and k > 3 then -- (no Titan yet)
			break
		end
		local trained = {} :: any
		for _, stat in StationConfig.STATS do
			trained[stat] = need
		end
		table.insert(rare, { s = s, stats = StationRules.versionStats(s) :: StationConfig.Stats, trained = trained })
	end
	local match = strength(team) / strength(rare)
	return if match >= RumbleRules.ODDS.easy then "easy" elseif match >= RumbleRules.ODDS.even then "even" else "hard"
end

-- The plan as the client sends it: a short string the server parses strictly (the router
-- checks only its length). "!" lets RUMBLE! go, "$7" sells card 7, then one token an animal in play order: an
-- act is its animal's slot, "m" or "g" (move, Guard), then w<move> t<foe> s<item slot> a<ally> c<card>:
-- "!;$7;1mw4t2c5;2gs1a3;3mw1t1". ("i", an item alone, went in decision 0164: an item rides on a move or Guard.) No
-- grade is ever sent: the server judges the presses (decision 0168, batch 3).
local KIND = { m = "move", g = "guard" }
local FIELD = { w = "move", t = "target", s = "item", a = "ally", c = "card" }

function RumbleRules.encode(plan: Plan): string
	local out = {}
	if plan.rumble then
		table.insert(out, "!")
	end
	if plan.sell then
		table.insert(out, "$" .. plan.sell)
	end
	for _, a in plan.acts do
		local t = tostring(a.unit) .. string.sub(a.kind, 1, 1)
		for _, letter in { "w", "t", "s", "a", "c" } do -- in a fixed order
			local v = (a :: any)[FIELD[letter]]
			if v then
				t ..= letter .. v
			end
		end
		table.insert(out, t)
	end
	return table.concat(out, ";")
end

-- The plan in `text`, or nil if anything in it is not a plan's.
function RumbleRules.decode(text: string): Plan?
	local plan: Plan = { acts = {} }
	for token in string.gmatch(text, "[^;]+") do
		if token == "!" then
			plan.rumble = true
		elseif string.match(token, "^%$%d+$") then
			plan.sell = tonumber(string.sub(token, 2))
		else
			local unit, kind, rest = string.match(token, "^(%d)([mg])(.*)$")
			if unit == nil or not string.match(rest :: string, "^[wtsac%d]*$") then
				return nil
			end
			local act: any = { unit = tonumber(unit), kind = KIND[kind :: string] }
			local used = 0
			for letter, digits in string.gmatch(rest :: string, "([wtsac])(%d+)") do
				act[FIELD[letter]] = tonumber(digits)
				used += #letter + #digits
			end
			if used ~= #(rest :: string) then
				return nil
			end
			table.insert(plan.acts, act)
		end
	end
	return plan
end

-- A number from 1 to n, from a seed that each call moves on (MINSTD: exact in doubles).
local function roll(state: { s: number }, n: number): number
	state.s = (state.s * 48271) % 2147483647
	return state.s % n + 1
end

local function seeded(b: Battle, salt: number, keys: boolean?): { s: number }
	local seed = if keys then b.keys else b.seed
	return { s = (seed + b.level * 104729 + b.turn * 7919 + salt * 131) % 2147483646 + 1 }
end

-- What a press pays: its grade's share.
function RumbleRules.pay(g: Grade): number
	return RumbleRules.PAY[g] or 0
end

-- A timed press `ms` from its mark, its windows `wide` times as wide.
function RumbleRules.judge(ms: number, wide: number?): Grade
	local w, d = wide or 1, math.abs(ms)
	return if d <= RumbleRules.WINDOW.perfect * w
		then "perfect"
		elseif d <= RumbleRules.WINDOW.great * w then "great"
		elseif d <= RumbleRules.WINDOW.good * w then "good"
		else "miss"
end

-- A mash of `n` presses in MASH_SECONDS.
function RumbleRules.mashGrade(n: number): Grade
	local m = RumbleRules.MASH
	return if n >= m.perfect then "perfect" elseif n >= m.great then "great" elseif n >= m.good then "good" else "miss"
end

-- A combo of three keys finished in `seconds` (nil: a wrong key or out of time).
function RumbleRules.comboGrade(seconds: number?): Grade
	local c = RumbleRules.COMBO_SECONDS
	return if seconds == nil
		then "miss"
		elseif seconds <= c.perfect then "perfect"
		elseif seconds <= c.great then "great"
		elseif seconds <= c.good then "good"
		else "miss"
end

-- The letter for a level's presses (gp_grade).
function RumbleRules.letter(pays: { number }): string
	if #pays == 0 then
		return "-"
	end
	local sum = 0
	for _, p in pays do
		sum += p
	end
	local avg = sum / #pays
	return if avg >= 0.97 then "S" elseif avg >= 0.9 then "A" elseif avg >= 0.84 then "B" else "C"
end

-- An animal's battle numbers: health, damage and Defence as in a wave fight (BattleRules.fighter); Speed
-- widens its dodges and Mana strengthens its cards (gp_stats). `titan`: it is the team's Titan.
function RumbleRules.unit(animal: Owned, titan: boolean?): Unit
	local f = BattleRules.fighter(animal, 1, 1)
	local sp = StationConfig.species(animal.s)
	local speed, mana = StationRules.stat(animal, "speed"), StationRules.stat(animal, "mana")
	local grown = 1 + RumbleRules.LEVEL_BONUS * StationRules.animalLevel(animal)
	local maxHp = math.floor(f.maxHp * grown)
	return {
		name = if sp then sp.name else animal.s,
		s = animal.s,
		v = animal.v,
		coat = StationRules.coatOf(animal) and (animal :: any).coat or nil,
		role = if titan then "titan" else StationRules.role(animal),
		hp = maxHp,
		maxHp = maxHp,
		dmg = math.floor(f.dmg * grown),
		def = f.def,
		wide = 1 + 0.5 * speed / (speed + 100),
		mana = 1 + mana / (mana + 100),
		spectral = f.spectral,
		charged = if f.energy > 0 then true else nil, -- (the wave fight's head start: its coat is `charged`)
		trait = RumbleRules.traitOf(animal.s, animal.v),
	}
end

-- The damage of `u`'s move of weight `w` with every press Perfect: times its animal's damage, MOVE_DAMAGE.
function RumbleRules.moveDamage(u: Unit, w: number): number
	return u.dmg * RumbleRules.MOVE_DAMAGE[w]
end

-- How much a hit of `raw` hurts an animal with Defence `def` (BattleRules' cut: 100 Defence halves it).
local function cut(raw: number, def: number): number
	return math.max(1, math.floor(raw * BattleRules.DEF_HALF / (BattleRules.DEF_HALF + def)))
end

local function alive(list: { any }): { number }
	local out = {}
	for i, x in list do
		if x.hp > 0 then
			table.insert(out, i)
		end
	end
	return out
end

-- The standing foe nearest slot `j` (gp_overkill: an attack on a fallen foe moves to the nearest), or nil.
local function nearest(b: Battle, j: number?): number?
	local best, gap = nil, math.huge
	for i, f in b.foes do
		local d = math.abs(i - (j or 1))
		if f.hp > 0 and d < gap then
			best, gap = i, d
		end
	end
	return best
end

local function cardOf(b: Battle, id: number?): (number?, Card?)
	for k, c in b.hand do
		if c.id == id then
			return k, c
		end
	end
	return nil, nil
end

-- The foes of wave `k` of the battle's level, sized from the team, or in a campaign battle from its number.
local function foesOf(b: Battle, k: number): { Foe }
	local hp, dmg = b.base.hp, b.base.dmg
	local L, sc = b.level, b.scripted
	if b.campaign then
		hp, dmg = RumbleRules.sized(RumbleRules.number(b.stage, L))
	end
	local st = RumbleRules.STAGES[b.stage]
	local ease = (st.ease or 1) * (if b.campaign then st.campaign or 1 else 1)
	local hpBy, dmgBy = if sc then sc.hp or 1 else ease, if sc then sc.dmg or 1 else ease
	local twist = if b.bounty then RumbleRules.TWISTS[b.bounty.twist] else nil
	if twist then
		hpBy, dmgBy = hpBy * (twist.hp or 1), dmgBy * (twist.dmg or 1)
	end
	local out = {}
	for _, code in b.waves[k] do
		local boss, elite = string.sub(code, 1, 1) == "*", string.sub(code, 1, 1) == "!"
		local id = if boss or elite then string.sub(code, 2) else code
		local cfg = StationConfig.foe(id)
		local kind = RumbleRules.KINDS[cfg and cfg.kind or "knight"] or RumbleRules.KINDS.knight
		local extra = if boss then RumbleRules.BOSS elseif elite then RumbleRules.ELITE else { hp = 1, dmg = 1 }
		local maxHp =
			math.max(1, math.floor(dmg * (RumbleRules.HITS + RumbleRules.HITS_LEVEL * L) * kind.hp * extra.hp * hpBy))
		local tactic = if boss or sc then nil else RumbleRules.TACTIC_OF[id]
		if tactic and RumbleRules.number(b.stage, L) < RumbleRules.TACTICS[tactic].from then
			tactic = nil
		end
		table.insert(out, {
			id = id,
			name = if cfg then cfg.name else id,
			hp = maxHp,
			maxHp = maxHp,
			dmg = math.max(
				1,
				math.floor(hp * (RumbleRules.SHARE + RumbleRules.SHARE_LEVEL * L) * kind.dmg * extra.dmg * dmgBy)
			),
			attack = kind.attack,
			-- (a charger's rush is its card)
			card = if (boss or elite) and tactic ~= "charger" then RumbleRules.CARD else nil,
			tactic = tactic,
			boss = boss or nil,
			elite = elite or nil,
			target = 1,
			next = kind.attack,
		})
	end
	return out
end

-- Level `L`'s waves of foe ids, from the battle's stage (a scripted battle: its one wave).
local function wavesOf(b: Battle, L: number): { { string } }
	if b.scripted then
		return { table.clone(b.scripted.foes) }
	end
	local r = seeded(b, 1)
	local st = RumbleRules.STAGES[b.stage]
	local pool = st.pools[math.min(#st.pools, (L - 1) // 3 + 1)]
	local out = {}
	local sizes = RumbleRules.WAVES[math.min(L, #RumbleRules.WAVES)]
	for k, n in sizes do
		local wave = {}
		if n == 0 then -- the boss and two of its guard
			wave = { pool[roll(r, #pool)], "*" .. st.boss, pool[roll(r, #pool)] }
		else
			for _ = 1, n do
				table.insert(wave, pool[roll(r, #pool)])
			end
			if L >= 4 and k == #sizes then -- the last wave of the later levels has an elite
				wave[1] = "!" .. (if st.elites then st.elites[roll(r, #st.elites)] else wave[1])
			end
		end
		table.insert(out, wave)
	end
	if b.stage == 1 and RumbleRules.INTRODUCES[L] then
		out[1][1] = RumbleRules.INTRODUCES[L]
	end
	return out
end

-- Every foe picks its target and what it does this turn (gp_intent, gp_target: shown while the player plans).
local function intents(b: Battle)
	local r = seeded(b, 2)
	local standing = alive(b.team)
	for _, f in b.foes do
		if f.hp > 0 and #standing > 0 then
			if f.tactic == "charger" then -- it winds up on one animal, then rushes that one
				local rush = f.next.name == RumbleRules.WINDUP.name
				if not rush or b.team[f.target].hp <= 0 then
					f.target = standing[roll(r, #standing)]
				end
				f.next = if rush then RumbleRules.RUSH else RumbleRules.WINDUP
			else
				f.target = standing[roll(r, #standing)]
				f.next = if f.card and b.turn % RumbleRules.CARD_EVERY == 0 then f.card else f.attack
			end
		end
	end
end

-- A new turn: stamina in, guards down, the foes' intents.
local function begin(b: Battle)
	b.turn += 1
	b.stamina = math.min(b.cap, b.stamina + (if b.turn == 1 then 0 else b.gain))
	b.sold, b.smoke, b.dodges, b.phase, b.roar = false, false, {}, "plan", nil
	for _, u in b.team do
		u.guard, u.exposed, u.brace, u.taunt = nil, nil, nil, nil
		u.tired, u.roared = u.roared, nil
		if u.trait == "wind" and u.hp > 0 and b.turn > 1 then
			u.hp = math.min(u.maxHp, u.hp + math.ceil(u.maxHp * RumbleRules.WIND))
		end
	end
	for _, f in b.foes do
		f.hexed = nil
	end
	local sc = b.scripted
	if sc and sc.ready then
		-- the intro: the charge is full on this turn whatever was pressed, and just short of it until then however
		-- well it was pressed, so the turn before is the Guard lesson's alone (QA sweep, PLAY-18, RUM-19)
		b.rumble = if b.turn >= sc.ready
			then math.max(b.rumble, RumbleRules.FULL)
			else math.min(b.rumble, RumbleRules.FULL - 1)
	end
	intents(b)
end

-- The battle's level as it stands, for `began`: read as the level begins.
-- One press more or less in the run of Perfect ones.
local function streak(b: Battle, g: Grade)
	b.streak = if g == "perfect" then b.streak + 1 else 0
	if b.streak > 0 and b.streak % RumbleRules.STREAK == 0 then
		b.stamina = math.min(b.cap, b.stamina + 1)
	end
end

local function snap(b: Battle): Snapshot
	local hp, hand = {}, {}
	for i, u in b.team do
		hp[i] = u.hp / u.maxHp
	end
	for i, c in b.hand do
		hand[i] = RumbleRules.kindOf(c)
	end
	return {
		stage = b.stage,
		level = b.level,
		seed = b.seed,
		hp = hp,
		hand = hand,
		points = b.points,
		sets = b.sets,
		charge = b.rumble,
		stars = table.clone(b.stars),
		retry = b.retry,
	}
end

-- Level `L` begins: its waves, its first wave out, stamina back to the start, items filled, nobody under FLOOR.
local function level(b: Battle, L: number)
	b.level, b.wave, b.turn = L, 1, 0
	b.waves = wavesOf(b, L)
	b.foes = foesOf(b, 1)
	b.stamina = if b.scripted then b.cap else math.max(RumbleRules.STAMINA_START, b.cap // 3)
	b.streak = 0
	b.pays, b.offer = {}, {}
	b.mark = { points = b.points, sets = b.sets }
	for _, it in b.items do
		it.left = 1
	end
	for _, u in b.team do
		u.hp = math.max(u.hp, math.ceil(u.maxHp * RumbleRules.FLOOR))
		u.spared = nil -- the Spectral coat holds once a level
		u.roared = nil -- (a level opens with its Roar ready)
		if u.charged then
			b.stamina = math.min(b.cap, b.stamina + RumbleRules.CHARGED_STAMINA)
		end
	end
	b.fell = false
	begin(b)
	b.began = snap(b)
end

-- A stage from its first level: the team fresh, a hand of HAND_START from the deck (a scripted battle: its whole
-- deck), no points, no stars, no charge (a scripted battle: its script's).
local function stage(b: Battle)
	b.team = {}
	for _, u in b.start do
		table.insert(b.team, table.clone(u))
	end
	local r, pile, sc = seeded(b, 3), table.clone(b.deck), b.scripted
	b.hand = {}
	for _ = 1, if sc then #pile else math.min(RumbleRules.HAND_START, #pile) do
		table.insert(b.hand, table.remove(pile, if sc then 1 else roll(r, #pile)) :: Card)
	end
	b.rumble, b.set, b.points, b.sets, b.stars = if sc then sc.charge or 0 else b.drums, 0, 0, 0, {}
	level(b, if b.bounty then b.bounty.level else 1)
end

-- A new battle for `team` (the player's three and their Titan, whose index is `titan`), with the two items
-- `items` (ids of ITEMS) in its slots. `opts` (decision 0167): its stage of the campaign, how its foes are sized,
-- the player's cards, what is locked, a level to resume from, or the intro's script. Nil only when `opts.resume`
-- was taken with a team of another size: that run is gone. A resumed level is dealt from `seed` like any other, not
-- from the seed it was first played with: leaving and coming back shows nothing of what is to come (QA sweep, SRV-6).
function RumbleRules.new(team: { Owned }, titan: number?, items: { string }, seed: number, opts: Options?): Battle?
	local o: Options = opts or {}
	local sc, from = o.scripted, o.resume
	if from and #from.hp ~= #team then
		return nil
	end
	local start, roomFrom, drums = {}, 0, 0
	local base = { hp = 0, dmg = 0 }
	for i, a in team do
		local u = RumbleRules.unit(a, i == titan)
		local camp = (a :: any).camp -- its owner's War Camp (StationProgress.fighters): the same on every animal
		drums = math.max(drums, RumbleRules.headStart(if camp then camp.charge else 100))
		base.hp += u.maxHp / #team
		base.dmg += u.dmg / #team
		if sc then -- (the intro's lessons are as written: decision 0177)
			u.trait = nil
		end
		if sc and sc.health then -- the Professor's blessing (the foes are sized without it)
			u.maxHp = math.floor(u.maxHp * sc.health)
			u.hp = u.maxHp
		end
		table.insert(start, u)
		roomFrom += StationRules.stat(a, "stamina")
	end
	local deck = {}
	for _, kind in if sc then sc.hand else o.deck or TEST_DECK do
		local of = OF_KIND[kind]
		if of then
			table.insert(deck, { id = #deck + 1, suit = of.suit, stars = of.stars, move = of.move })
		end
	end
	local slots = {}
	for _, it in items do
		-- (the same item twice is one item, whatever a request names: QA sweep, ECO-16)
		if RumbleRules.ITEMS[it] and #slots < 2 and not (slots[1] and slots[1].id == it) then
			table.insert(slots, { id = it, left = 1 })
		end
	end
	local b: Battle = {
		seed = math.max(1, math.floor(seed) % 2147483646),
		keys = math.max(1, math.floor(seed) % 2147483646), -- (the server gives the battle another: Rumble.start)
		stage = math.clamp(math.floor((if from then from.stage else o.stage) or 1), 1, #RumbleRules.STAGES),
		campaign = o.campaign or nil,
		locked = o.locked or nil,
		scripted = sc,
		bounty = o.bounty,
		tower = o.tower,
		base = base,
		fell = false,
		stars = {},
		retry = if from then from.retry else nil,
		began = nil :: any, -- (`level` sets it)
		level = 1,
		wave = 1,
		waves = {},
		turn = 0,
		phase = "plan",
		team = {},
		foes = {},
		deck = deck,
		hand = {},
		stamina = 0,
		cap = RumbleRules.CAP + (if sc then RumbleRules.SCRIPT_ROOM else roomFrom // RumbleRules.STAMINA_ROOM),
		guardBack = RumbleRules.GUARD_BACK + (if sc then 0 else roomFrom // RumbleRules.GUARD_ROOM),
		gain = RumbleRules.STAMINA_TURN
			+ (if sc then 0 else math.min(RumbleRules.GAIN_MAX, roomFrom // RumbleRules.STAMINA_GAIN)),
		set = 0,
		points = 0,
		sets = 0,
		mark = { points = 0, sets = 0 },
		rumble = 0,
		drums = drums,
		items = slots,
		smoke = false,
		sold = false,
		dodges = {},
		offer = {},
		streak = 0,
		pays = {},
		start = start,
	}
	local twist = if o.bounty then RumbleRules.TWISTS[o.bounty.twist] else nil
	if twist and twist.gain then -- (Drought: decision 0174)
		b.gain = twist.gain
	end
	stage(b)
	if from then -- the level it had reached, as that level began: health shares, the cards still owned, the score
		for i, u in b.team do
			u.hp = math.clamp(math.floor(u.maxHp * from.hp[i] + 0.5), 0, u.maxHp)
		end
		local pile = table.clone(b.deck)
		b.hand = {}
		for _, kind in from.hand do
			for k, c in pile do
				if RumbleRules.kindOf(c) == kind then
					table.insert(b.hand, table.remove(pile, k) :: Card)
					break
				end
			end
		end
		b.points, b.sets, b.rumble, b.stars = from.points, from.sets, from.charge, table.clone(from.stars)
		level(b, math.clamp(math.floor(from.level), 1, RumbleRules.LEVELS))
	end
	return b
end

-- The level being played as it began (decision 0167 H): what a save keeps so the run can resume there, through
-- `new`'s `resume`. The same whenever it is asked during the level.
function RumbleRules.snapshot(b: Battle): Snapshot
	return b.began
end

-- A set's rank at `value` points: its name, its tier (1 to #RANKS) and how far it is from this rank to the next
-- (0 to 1; 1 at the top rank).
function RumbleRules.rank(value: number): (string, number, number)
	local ranks = RumbleRules.RANKS
	local v = math.clamp(value, 0, RumbleRules.TOP)
	local tier = 1
	for i, r in ranks do
		if v >= r.at then
			tier = i
		end
	end
	local nxt = ranks[tier + 1]
	return ranks[tier].name, tier, if nxt then (v - ranks[tier].at) / (nxt.at - ranks[tier].at) else 1
end

-- RUMBLE!'s strength at a charge of `value` (a battle's `rumble`): its step in CHARGE (0 under FULL: not ready),
-- its power and whether the Titan joins.
function RumbleRules.charge(value: number): (number, number, boolean)
	local step = 0
	for i, c in RumbleRules.CHARGE do
		if value >= c.at then
			step = i
		end
	end
	local c = RumbleRules.CHARGE[step]
	return step, if c then c.power else 0, c ~= nil and c.titan == true
end

-- The level's and the stage's overall rating (decision 0165): their points, their sets and the rank their
-- average set earns.
export type Overall = { points: number, sets: number, rank: string }
function RumbleRules.overall(b: Battle): (Overall, Overall)
	local function of(points: number, sets: number): Overall
		return { points = points, sets = sets, rank = (RumbleRules.rank(points / math.max(1, sets))) }
	end
	return of(b.points - b.mark.points, b.sets - b.mark.sets), of(b.points, b.sets)
end

-- The standing Titan's slot, the one a full-charge RUMBLE! or a combo of three brings in (nil when it is down or
-- absent).
function RumbleRules.titan(b: Battle): number?
	for i, x in b.team do
		if x.role == "titan" and x.hp > 0 then
			return i
		end
	end
	return nil
end

-- A card's stamina.
function RumbleRules.cost(c: Card): number
	local mc = c.move and RumbleRules.MOVE_CARDS[c.move]
	return if mc then mc.cost else RumbleRules.COST[c.stars]
end

-- Why card `c` cannot ride on `act` of `u`, or nil when it can (gp_card_item: Defence and Utility cards may ride
-- on Guard, an Attack card needs a move; gp_titan_suit: the Titan takes no card). A move not chosen
-- yet (`act.move` nil) is not judged, so the client can ask before the move is picked.
function RumbleRules.fits(u: Unit, act: Act, c: Card): string?
	if u.role == "titan" then
		return "suit"
	end
	if c.suit == "move" then
		if RumbleRules.MOVE_CARDS[c.move or ""] == nil then
			return "card"
		elseif act.kind ~= "move" then
			return "needs_move"
		end
		local m = RumbleRules.MOVES[u.role][act.move or 0]
		if m and m.heal then
			return "no_damage"
		elseif m and m.all and c.move == "sweep" then
			return "already_all"
		end
		return nil
	end
	if c.suit ~= u.role then
		return "suit"
	elseif c.suit == "attack" and act.kind ~= "move" then
		return "needs_move"
	end
	return nil
end

-- What `plan` costs in stamina after its sale, or nil and why it cannot be played. The client asks it to
-- light GO; the server asks it before resolving. Its acts go in team order (decision 0164: no choosing who goes
-- first), each a move or Guard with at most an item and a card (`fits`). `partial`: a part-planned turn, so an
-- animal with no act is not refused (`best` on the plan so far); everything else is. A `locked` battle (decision
-- 0167 E) refuses a sale and an item: "locked".
function RumbleRules.check(b: Battle, plan: Plan, partial: boolean?): (number?, string?)
	if b.phase ~= "plan" then
		return nil, "phase"
	end
	local stamina = b.stamina
	if plan.sell ~= nil then
		if b.locked then
			return nil, "locked"
		end
		local _, c = cardOf(b, plan.sell)
		if c == nil or b.sold then
			return nil, "sell"
		end
		stamina += RumbleRules.SELL[c.stars]
	end
	if plan.rumble and b.rumble < RumbleRules.FULL then
		return nil, "rumble"
	end
	local seen, cards, uses = {}, {}, {}
	local cost, last = 0, 0
	for _, act in plan.acts do
		local u = b.team[act.unit]
		if u == nil or u.hp <= 0 or seen[act.unit] then
			return nil, "unit"
		end
		if act.unit < last then
			return nil, "order"
		end
		seen[act.unit], last = true, act.unit
		if act.kind == "move" then
			local m = RumbleRules.MOVES[u.role][act.move or 0]
			if m == nil then
				return nil, "move"
			end
			cost += m.cost
			local f = b.foes[act.target or 0]
			if f == nil or f.hp <= 0 then
				return nil, "target"
			end
		elseif act.kind ~= "guard" then
			return nil, "kind"
		elseif u.tired then -- (only a Titan is ever tired)
			return nil, "tired"
		elseif u.role == "titan" then
			cost += RumbleRules.ROAR_COST
		end
		if act.item ~= nil then
			if b.locked then
				return nil, "locked"
			end
			local slot = b.items[act.item]
			uses[act.item] = (uses[act.item] or 0) + 1
			if slot == nil or uses[act.item] > slot.left then
				return nil, "item"
			end
			local ally = b.team[act.ally or 0]
			if
				(slot.id == "feather" and (ally == nil or ally.hp > 0))
				or (slot.id == "pods" and (ally == nil or ally.hp <= 0))
			then
				return nil, "ally"
			end
		end
		if act.card ~= nil then
			local _, c = cardOf(b, act.card)
			if c == nil or cards[act.card] or act.card == plan.sell then
				return nil, "card"
			end
			cards[act.card] = true
			local why = RumbleRules.fits(u, act, c)
			if why then
				return nil, why
			end
			cost += RumbleRules.cost(c)
		end
	end
	for i, u in b.team do
		if u.hp > 0 and not seen[i] and not partial then
			return nil, "unplanned"
		end
	end
	if cost > stamina then
		return nil, "stamina"
	end
	return cost, nil
end

-- The presses `plan` asks for, in order (gp_pattern: a move's are always its class's; a card's are shuffled,
-- its stars + 1 of them): a "rumble" segment (one mash) first when the plan lets RUMBLE! go, then every act's
-- "move" segment in team order (a move card's extras ride on it), then every power card's "power" segment in
-- team order: the finishers (decision 0164, cards after every move). A "power" segment is pressed only when the
-- chain has reached its `need` by then.
function RumbleRules.presses(b: Battle, plan: Plan): { Segment }
	local r = seeded(b, 4, true)
	local horn = 0
	for _, act in plan.acts do -- a War Horn on any act lowers every card's need this turn
		local slot = b.items[act.item or 0]
		if slot and slot.id == "horn" then
			horn += RumbleRules.HORN
		end
	end
	local function combo(): { string }
		return {
			RumbleRules.KEYS[roll(r, 4)],
			RumbleRules.KEYS[roll(r, 4)],
			RumbleRules.KEYS[roll(r, 4)],
		}
	end
	local out: { Segment } = {}
	if plan.rumble then
		table.insert(out, { unit = 0, kind = "rumble", presses = { { kind = "mash" } } })
	end
	local cards: { { act: Act, c: Card } } = {}
	for _, act in plan.acts do
		local u = b.team[act.unit]
		local _, c = cardOf(b, act.card)
		local list, extra = {}, 0
		if act.kind == "move" then
			local m = RumbleRules.MOVES[u.role][act.move :: number]
			local mc = c and c.move and RumbleRules.MOVE_CARDS[c.move]
			extra = if mc then mc.extra else 0
			local kind = RumbleRules.PRESS[u.role]
			for _ = 1, m.weight + extra do
				table.insert(list, { kind = kind, keys = if kind == "combo" then combo() else nil })
			end
		elseif u.role == "titan" then -- its Roar
			list = { { kind = "mash" } }
		end
		table.insert(out, { unit = act.unit, kind = "move", presses = list, extra = extra })
		if c and c.suit ~= "move" then
			table.insert(cards, { act = act, c = c })
		end
	end
	for _, x in cards do -- the finishers (decision 0164, cards after every move), in team order
		local power = {}
		for _ = 1, x.c.stars + 1 do
			-- (the intro's cards roll only the three presses it teaches)
			local kind = ({ "tap", "stop", "combo", "hold" })[roll(r, if b.scripted then 3 else 4)]
			table.insert(power, { kind = kind, keys = if kind == "combo" then combo() else nil })
		end
		local need = math.max(0, RumbleRules.CHAIN[x.c.stars] - horn)
		table.insert(out, { unit = x.act.unit, kind = "power", presses = power, need = need, card = x.c })
	end
	return out
end

-- The combos `plan` lines up: each stars that two or more of its cards share, with how many (gp_combo_show).
-- None in a `locked` battle.
function RumbleRules.combos(b: Battle, plan: Plan): { { stars: number, n: number } }
	local count = { 0, 0, 0 }
	for _, act in if b.locked then {} else plan.acts do
		local _, c = cardOf(b, act.card)
		if c and c.suit ~= "move" then
			count[c.stars] += 1
		end
	end
	local out = {}
	for stars, n in count do
		if n >= 2 then
			table.insert(out, { stars = stars, n = n })
		end
	end
	return out
end

export type ReachRow = {
	move: { string }, -- the move's press kinds, its card's extras last
	extra: number,
	power: { string },
	need: number?, -- the chain its power card needs
	most: number?, -- the chain when its card comes up (after every move and every earlier card)
	wasted: boolean,
}
-- The plan's presses if none is missed, walked as `resolve` walks the grades: each animal's press kinds, its
-- power card's need, the chain when the card comes up, and whether it is wasted (its presses then do not run).
function RumbleRules.reach(b: Battle, plan: Plan): { presses: number, units: { [number]: ReachRow } }
	local units: { [number]: ReachRow } = {}
	local count, chain = 0, 0
	for _, seg in RumbleRules.presses(b, plan) do
		if seg.kind == "rumble" then
			count += #seg.presses
			continue
		end
		local row = units[seg.unit] or { move = {}, extra = 0, power = {}, wasted = false }
		units[seg.unit] = row
		local kinds = if seg.kind == "power" then row.power else row.move
		for _, p in seg.presses do
			table.insert(kinds, p.kind)
		end
		if seg.kind == "power" then
			row.need, row.most, row.wasted = seg.need, chain, chain < (seg.need :: number)
			if row.wasted then
				continue
			end
		else
			row.extra = seg.extra or 0
		end
		count += #seg.presses
		chain += #seg.presses
	end
	return { presses = count, units = units }
end

-- Points scored: onto the stage's points and RUMBLE!'s charge (kept up to the last CHARGE step), and onto the
-- set unless `bonus` (a dodge's: the set is the attacks').
local function fill(b: Battle, amount: number, bonus: boolean?)
	if not bonus then
		b.set += amount
	end
	b.points += amount
	b.rumble = math.min(RumbleRules.CHARGE[#RumbleRules.CHARGE].at, b.rumble + amount)
end

-- A Miss press takes `share` of the set's points off (the set may fall a rank), the stage's and the charge's with
-- them.
local function lose(b: Battle, share: number)
	local d = b.set * share
	b.set -= d
	b.points -= d
	b.rumble = math.max(0, b.rumble - d)
end

-- Every event carries the set's points (`meter`: what the gauge shows), the stage's and the charge as they stood
-- once the event was done, so the client can move them at the impact.
local function log(events: { Event }, b: Battle, e: Event)
	e.meter, e.points, e.charge = b.set, b.points, b.rumble
	table.insert(events, e)
end

-- `raw` on foe `j`: what it took and whether it fell (`bonus`: a dodge's hit back, whose KO is off the set). `by`:
-- the animal whose move or card it is, for its trait; `light`: a move armour halves.
local function strike(b: Battle, j: number, raw: number, bonus: boolean?, by: Unit?, light: boolean?): Strike
	local f, sc = b.foes[j], b.scripted
	local trait = if by then by.trait else nil
	if trait == "hunter" and f.hp * 2 < f.maxHp then
		raw *= RumbleRules.HUNTER
	elseif trait == "ambusher" and f.hp == f.maxHp then
		raw *= RumbleRules.AMBUSH
	elseif trait == "breaker" and (f.elite or f.boss) then
		raw *= RumbleRules.BREAKER
	end
	if light and f.tactic == "armoured" and not f.hexed and trait ~= "breaker" then
		raw *= RumbleRules.ARMOUR
	end
	-- (the intro's third battle: no foe falls before the turn RUMBLE! is ready, `Script.ready`)
	local most = if sc and sc.ready and b.turn < sc.ready then f.hp - 1 else f.hp
	raw *= if b.roar then RumbleRules.ROAR_HIT else 1
	local dmg = math.min(most, math.max(1, math.floor(raw * (if f.hexed then RumbleRules.HEX else 1))))
	f.hp -= dmg
	if f.hp <= 0 then
		fill(b, RumbleRules.FILL.ko, bonus)
	end
	return { foe = j, dmg = dmg, ko = f.hp <= 0 or nil }
end

-- Hits on every standing foe, `raw` each.
local function sweep(b: Battle, raw: number, by: Unit?): { Strike }
	local out = {}
	for _, j in alive(b.foes) do
		table.insert(out, strike(b, j, raw, nil, by))
	end
	return out
end

-- The next wave comes in, or the level is won (an offer of cards to pick), or the stage (a scripted battle and the
-- daily bounty: their one level).
local function onward(b: Battle, events: { Event })
	if #alive(b.foes) > 0 then
		return
	end
	if b.wave < #b.waves then
		b.wave += 1
		b.foes = foesOf(b, b.wave)
		log(events, b, { t = "wave", wave = b.wave })
		return
	end
	-- the level's stars (decision 0167 G): the win, nobody knocked out in it, a level rating of S or better (A in
	-- the first regions: `starTier`)
	local won, all = RumbleRules.overall(b)
	local _, tier = RumbleRules.rank(won.points / math.max(1, won.sets))
	local stars = 1 + (if b.fell then 0 else 1) + (if tier >= RumbleRules.starTier(b.stage) then 1 else 0)
	b.stars[b.level] = stars
	log(events, b, { t = "won", level = b.level, grade = RumbleRules.letter(b.pays), overall = won, stars = stars })
	local climbs = b.tower and b.stage < #RumbleRules.STAGES -- (the tower goes on past a boss)
	if (b.level >= RumbleRules.LEVELS and not climbs) or b.scripted or b.bounty then
		events[#events].stage = all
		b.phase, b.rumble = "cleared", 0
		return
	end
	local r, held = seeded(b, 5), {}
	for _, c in b.hand do
		held[c.id] = true
	end
	local pile = {}
	for _, c in b.deck do
		if not held[c.id] then
			table.insert(pile, c)
		end
	end
	b.offer = {}
	for _ = 1, math.min(RumbleRules.OFFER, #pile) do
		table.insert(b.offer, table.remove(pile, roll(r, #pile)) :: Card)
	end
	b.phase = "pick"
end

-- The healers' turn (decision 0177): the first one standing heals the most hurt foe, itself among them.
local function heal(b: Battle, events: { Event })
	for j, f in b.foes do
		if f.hp <= 0 or f.tactic ~= "healer" then
			continue
		end
		local who, low = nil, 1
		for k, o in b.foes do
			if o.hp > 0 and o.hp / o.maxHp < low then
				who, low = k, o.hp / o.maxHp
			end
		end
		if who then
			local o = b.foes[who]
			local amount = math.min(o.maxHp - o.hp, math.ceil(f.maxHp * RumbleRules.FOE_HEAL))
			o.hp += amount
			log(events, b, { t = "mend", foe = j, ally = who, amount = amount })
		end
		return
	end
end

-- What follows the team's part of a turn: the foes' healers, then the Legion's hits wait as dodges.
local function theirs(b: Battle, events: { Event })
	heal(b, events)
	onward(b, events)
	if b.phase == "plan" then
		local fresh = false
		for _, e in events do
			if e.t == "wave" then
				fresh = true
			end
		end
		if fresh then -- a new wave walks in: no attacks this turn
			begin(b)
		else
			RumbleRules.ready(b)
			if #b.dodges == 0 then -- every foe is winding up: the next turn at once
				RumbleRules.dodge(b, {}, true)
			elseif b.scripted and b.scripted.block then -- the intro, before dodges are taught: the team blocks by itself
				for _, e in RumbleRules.dodge(b, table.create(#b.dodges, "great"), true) or {} do
					table.insert(events, e)
				end
			elseif RumbleRules.slight(b) then -- too small to dodge: each lands as a Good dodge lets it, in one event
				log(events, b, { t = "glance", hits = RumbleRules.dodge(b, table.create(#b.dodges, "good"), true) })
			end
		end
	end
end

-- `resolve` once `check` has passed the plan at `cost` (and `best` on a copy): the grades' fit, then the turn.
local function play(b: Battle, plan: Plan, grades: { p: { Grade }, mash: number? }, cost: number): ({ Event }?, string?)
	local segments = RumbleRules.presses(b, plan)
	-- walk the grades once to check they fit the presses before anything changes
	local chain, at = 0, 0
	local hexes: { number } = {}
	local roar: { unit: number, grade: Grade }? = nil
	for _, seg in segments do
		if seg.kind ~= "power" or chain >= (seg.need :: number) then
			for _ = 1, #seg.presses do
				at += 1
				local g = grades.p[at]
				if RumbleRules.PAY[g or ""] == nil then
					return nil, "grades"
				end
				if seg.kind == "move" and b.team[seg.unit].role == "titan" then
					for _, a in plan.acts do
						if a.unit == seg.unit and a.kind == "guard" then
							roar = { unit = seg.unit, grade = g }
						end
					end
				end
				if seg.kind ~= "rumble" and g ~= "miss" then -- gp_miss_rule: a Miss adds nothing, breaks nothing
					chain += 1
					for _, a in plan.acts do
						if seg.kind == "move" and a.unit == seg.unit and a.kind == "move" then
							if RumbleRules.MOVES[b.team[a.unit].role][a.move :: number].hex then
								table.insert(hexes, a.target :: number)
							end
						end
					end
				end
			end
		end
	end
	if at ~= #grades.p then
		return nil, "grades"
	end

	local events: { Event } = {}
	b.set = 0 -- a new set: the gauge rates it from nothing
	b.sets += 1
	if plan.sell then
		local k, c = cardOf(b, plan.sell)
		table.remove(b.hand, k :: number)
		b.stamina += RumbleRules.SELL[(c :: Card).stars]
		b.sold = true
		log(events, b, { t = "sell", card = c })
	end
	b.stamina -= cost
	if roar then -- first of all, so the whole turn is under it
		b.team[roar.unit].roared = true
		b.roar = RumbleRules.ROAR_CUT[roar.grade]
		log(events, b, { t = "roar", unit = roar.unit, grade = roar.grade, cut = b.roar })
	end
	for _, j in hexes do
		b.foes[j].hexed = true
	end
	for _, a in plan.acts do
		if a.kind == "move" then
			local u = b.team[a.unit]
			local m = RumbleRules.MOVES[u.role][a.move :: number]
			u.exposed, u.brace, u.taunt = m.exposed, m.brace, m.taunt
		end
	end
	chain, at = 0, 0
	local fired: { [number]: { { unit: number, dmg: number } } } = { {}, {}, {} }
	for _, seg in segments do
		local u = b.team[seg.unit]
		local act: Act? = nil
		for _, a in plan.acts do
			if a.unit == seg.unit then
				act = a
			end
		end
		-- `idle`: an attack that comes up with no foe left to hit (the animals before it felled them all). Its presses
		-- were made before anyone knew, so they score nothing, take nothing off the set and are left out of the level's
		-- letter (QA sweep, PLAY-11); they still count in the chain, so a card after them comes back as before.
		local function take(idle: boolean?): { Grade }
			local gs = {}
			for _ = 1, #seg.presses do
				at += 1
				local g = grades.p[at]
				table.insert(gs, g)
				if idle then
					chain += if g ~= "miss" then 1 else 0
					continue
				end
				table.insert(b.pays, RumbleRules.pay(g))
				streak(b, g)
				if g == "perfect" then
					fill(b, RumbleRules.FILL.perfect)
				elseif g == "great" then
					fill(b, RumbleRules.FILL.great)
				elseif g == "miss" and seg.kind ~= "rumble" then
					lose(b, RumbleRules.LOSE.miss)
				end
				if seg.kind ~= "rumble" and g ~= "miss" then
					chain += 1
				end
			end
			return gs
		end
		if seg.kind == "rumble" then
			-- read before its own mash press scores: the charge the player armed
			local _, power, joins = RumbleRules.charge(b.rumble)
			take()
			local team = 0
			for _, x in b.team do
				if x.hp > 0 then
					team += x.dmg
				end
			end
			local mash = math.clamp(grades.mash or 0, 0, RumbleRules.RUMBLE_MASH)
			local raw = team * RumbleRules.RUMBLE_MULT * (1 + mash / RumbleRules.RUMBLE_MASH) * power
			local titan = nil
			if joins then -- the standing Titan joins with its ★★★, as in a combo of three
				for i, x in b.team do
					if x.role == "titan" and x.hp > 0 then
						titan = i
						raw += x.dmg * RumbleRules.CARD_BASE * RumbleRules.POWER[3] * x.mana
					end
				end
			end
			b.rumble = 0 -- spent whole before the sweep, so its own KOs charge the next a little
			log(events, b, { t = "rumble", mash = mash, power = power, titan = titan, hits = sweep(b, raw) })
			continue
		end
		local a = act :: Act
		if u.hp <= 0 then -- (cannot happen in a turn: nothing hits the team until the dodges)
			continue
		end
		if seg.kind == "move" then
			if a.item then -- its item first, no presses (decision 0164)
				local slot = b.items[a.item]
				slot.left -= 1
				local e: Event = { t = "item", unit = seg.unit, item = slot.id, ally = a.ally }
				local ally = b.team[a.ally or 0]
				if slot.id == "feather" then
					ally.hp = math.ceil(ally.maxHp / 2)
				elseif slot.id == "pods" then
					ally.hp = math.min(ally.maxHp, ally.hp + math.ceil(ally.maxHp * RumbleRules.HEAL_PODS))
				elseif slot.id == "gourd" then
					b.smoke = true
				end
				e.hp = if slot.id == "feather" or slot.id == "pods" then ally.hp else nil -- its ally's health now
				log(events, b, e)
			end
			local mv = if a.kind == "move" then RumbleRules.MOVES[u.role][a.move :: number] else nil
			local idle = mv ~= nil and not mv.heal and #alive(b.foes) == 0
			local gs = take(idle)
			if a.kind == "guard" and u.role == "titan" then
				local j = nearest(b, 1) -- it roared at the turn's start; it still Stomps, as hard as that press
				local pay = math.max(if b.scripted then b.scripted.floor or 0 else 0, RumbleRules.pay(gs[1]))
				if j and pay > 0 then
					local stomp = RumbleRules.MOVES.titan[1]
					local hit = strike(b, j, RumbleRules.moveDamage(u, stomp.weight) * pay, nil, u, true)
					log(events, b, { t = "move", unit = seg.unit, name = stomp.name, grades = gs, hits = { hit } })
				end
			elseif a.kind == "guard" then
				u.guard = true
				if RumbleRules.rests(u) then
					b.stamina = math.min(b.cap, b.stamina + b.guardBack)
				end
				log(
					events,
					b,
					{ t = "guard", unit = seg.unit, stamina = if RumbleRules.rests(u) then b.guardBack else nil }
				)
			elseif idle and mv then -- nothing to hit: a move card on it stays in the hand, its stamina back
				local _, held = cardOf(b, a.card)
				local back = mv.cost + (if held and held.suit == "move" then RumbleRules.cost(held) else 0)
				b.stamina = math.min(b.cap, b.stamina + back)
				log(events, b, { t = "move", unit = seg.unit, name = mv.name, grades = gs, hits = {}, idle = true })
			else
				local m = RumbleRules.MOVES[u.role][a.move :: number]
				local per = RumbleRules.moveDamage(u, m.weight) / m.weight
				local paid = 0
				local floor = if b.scripted then b.scripted.floor or 0 else 0 -- the intro: a Miss still lands, softly
				for _, g in gs do
					paid += per * math.max(floor, RumbleRules.pay(g))
				end
				if #gs ~= m.weight then -- a move card's extra presses add effort and chain, not damage
					paid = paid * m.weight / #gs
				end
				local k, held = cardOf(b, a.card)
				local mc = if held and held.suit == "move" then held else nil
				local e: Event = { t = "move", unit = seg.unit, name = m.name, grades = gs, hits = {}, card = mc }
				if m.heal then -- Mend: the most hurt standing teammate
					local who, low = seg.unit, math.huge
					for i, x in b.team do
						if x.hp > 0 and x.hp / x.maxHp < low then
							who, low = i, x.hp / x.maxHp
						end
					end
					local x = b.team[who]
					local quality = paid / RumbleRules.moveDamage(u, m.weight)
					local healed = math.min(x.maxHp - x.hp, math.floor(x.maxHp * RumbleRules.MEND_SHARE * quality))
					x.hp += healed
					e.heal = { unit = who, amount = healed }
				else
					local all = m.all or (mc ~= nil and mc.move == "sweep")
					local function blow(): { Strike }
						local out: { Strike } = {}
						-- (run again for Double: a felled target passes it on)
						for _, j in if all then alive(b.foes) else { nearest(b, a.target) :: number } do
							local f = b.foes[j]
							local more = if m.finish and f.hp * 2 < f.maxHp then RumbleRules.FINISH else 1
							local raw = paid * more * (if all then RumbleRules.ALL_SHARE else 1)
							table.insert(out, strike(b, j, raw, nil, u, m.weight <= RumbleRules.ARMOUR_BOXES))
						end
						return out
					end
					e.hits = blow()
					if mc and mc.move == "double" and #alive(b.foes) > 0 then
						e.again = blow()
					end
					local dealt = 0
					for _, list in { e.hits, e.again or {} } do
						for _, h in list do
							dealt += h.dmg
						end
					end
					if mc and mc.move == "drain" then
						local standing = alive(b.team)
						local each = math.floor(dealt * RumbleRules.DRAIN_SHARE / math.max(1, #standing))
						e.drain = {}
						for _, i in standing do
							local x = b.team[i]
							local amount = math.min(x.maxHp - x.hp, each)
							if amount > 0 then
								x.hp += amount
								table.insert(e.drain, { unit = i, amount = amount })
							end
						end
					end
					local own = math.min(u.maxHp - u.hp, math.floor(dealt * RumbleRules.LEECH))
					if u.trait == "leech" and own > 0 then
						u.hp += own
						e.drain = e.drain or {}
						table.insert(e.drain, { unit = seg.unit, amount = own })
					end
				end
				if mc then -- played, it is back in the deck next battle, like a power card
					table.remove(b.hand, k :: number)
				end
				if m.refund and not table.find(gs, "miss") and b.stamina < b.cap then
					b.stamina += 1
					e.refund = 1
				end
				log(events, b, e)
			end
		else -- a card, a finisher after every move
			local c = seg.card :: Card
			local k = cardOf(b, c.id) :: number
			if chain < (seg.need :: number) then
				table.remove(b.hand, k) -- wasted, it is back in the deck next battle (gp_keep)
				log(events, b, { t = "card", unit = seg.unit, card = c, fired = false, chain = chain, need = seg.need })
				continue
			end
			local j = nearest(b, a.target) -- the moves came first: a felled foe passes it on, as a move does
			local gs = take(j == nil) -- (with the field clear its presses score nothing, as an idle move's)
			if j == nil then -- the moves cleared the field: no fill, no combo; the card and its stamina come back
				b.stamina = math.min(b.cap, b.stamina + RumbleRules.cost(c))
				log(events, b, {
					t = "card",
					unit = seg.unit,
					card = c,
					fired = false,
					kept = true,
					chain = chain,
					need = seg.need,
					grades = gs,
				})
				continue
			end
			table.remove(b.hand, k) -- played, it is back in the deck next battle (gp_keep)
			local sum = 0
			for _, g in gs do
				sum += RumbleRules.pay(g)
			end
			local quality = math.max(RumbleRules.POWER_FLOOR, sum / #gs)
			local raw = u.dmg * RumbleRules.CARD_BASE * RumbleRules.POWER[c.stars] * u.mana * quality
			local hits: { Strike }
			if c.stars == 1 then -- gp_attack: one foe, then every foe, then every foe and harder
				hits = { strike(b, j, raw, nil, u) }
			elseif c.stars == 2 then
				hits = { strike(b, j, raw, nil, u) }
				for _, o in alive(b.foes) do
					if o ~= j then
						table.insert(hits, strike(b, o, raw * 0.5, nil, u))
					end
				end
			else
				hits = sweep(b, raw, u)
			end
			fill(b, RumbleRules.FILL.card[c.stars])
			table.insert(fired[c.stars], { unit = seg.unit, dmg = raw })
			log(events, b, {
				t = "card",
				unit = seg.unit,
				card = c,
				fired = true,
				chain = chain,
				need = seg.need,
				grades = gs,
				hits = hits,
			})
		end
	end
	for stars, list in fired do -- the combos: a joint hit after all the cards (none in a locked battle)
		if #list >= 2 and #alive(b.foes) > 0 and not b.locked then
			local sum = 0
			for _, x in list do
				sum += x.dmg
			end
			local raw = sum * RumbleRules.COMBO_SHARE * #list
			local titan = nil
			if #list >= 3 then
				for i, x in b.team do
					if x.role == "titan" and x.hp > 0 then
						titan = i
						raw += x.dmg * RumbleRules.CARD_BASE * RumbleRules.POWER[stars] * x.mana
					end
				end
			end
			fill(b, RumbleRules.FILL.combo * #list)
			local units = {}
			for _, x in list do
				table.insert(units, x.unit)
			end
			log(events, b, { t = "combo", stars = stars, units = units, titan = titan, hits = sweep(b, raw) })
		end
	end
	theirs(b, events)
	return events, nil
end

-- The turn as the player pressed it: `grades.p` holds a grade for every press run, in order (a power
-- segment's only when it ran), `grades.mash` the RUMBLE!'s presses. Returns what happened, in order, or nil
-- and why. Then the Legion's dodges wait in `b.dodges` (phase "dodge"), unless the wave fell.
-- The grades are the server's own (`finish`): never pass it a grade a client sent (rule 4; decision 0168, batch 3).
function RumbleRules.resolve(b: Battle, plan: Plan, grades: { p: { Grade }, mash: number? }): ({ Event }?, string?)
	local cost, why = RumbleRules.check(b, plan)
	if cost == nil then
		return nil, why
	end
	return play(b, plan, grades, cost)
end

local function clone(t: any): any -- a Battle has no cycles
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in t do
		out[k] = clone(v)
	end
	return out
end

-- One row of a forecast: a turn event that scores (rumble, item, guard, move, card or combo), what it adds to the
-- meter and the damage and healing it does.
export type Row = {
	t: string,
	unit: number?, -- the animal's (a combo's: nil)
	card: Card?, -- a card row's card
	fired: boolean?, -- a card row: fired; false and `kept`: it comes back to the hand
	kept: boolean?,
	stars: number?, -- a combo's
	score: number,
	damage: number,
	heal: number,
	ko: number, -- foes it fells
	hits: { Strike }, -- every strike of it, in order: the HUD reads what the acts before a move leave of a foe
	idle: boolean?, -- a move row: an attack with no foe left to hit
}
export type Forecast = { gain: number, damage: number, heal: number, rows: { Row } }

-- The turn `plan` would play if every press were Perfect and RUMBLE!'s mash maxed (SHANNON 2026-12-07: "the
-- predicted score and damage youll get"): resolved on a copy, so KOs, combos and fired cards all count, and `b`
-- is never touched. Each scoring event is a row with the points it adds to the set; `gain` is their sum, the set's
-- predicted points (`grade`: every press that grade instead). A part-planned turn counts its acts; a plan the rules refuse otherwise forecasts nothing.
function RumbleRules.forecast(b: Battle, plan: Plan, grade: Grade?): Forecast
	local out: Forecast = { gain = 0, damage = 0, heal = 0, rows = {} }
	local cost = RumbleRules.check(b, plan, true)
	if cost == nil then
		return out
	end
	local p = table.create(RumbleRules.reach(b, plan).presses, grade or "perfect")
	local mash = if grade then RumbleRules.MASH[grade] or 0 else RumbleRules.RUMBLE_MASH
	local events = play(clone(b), plan, { p = p, mash = mash }, cost) or {}
	local before = 0 -- (a set starts from nothing)
	local hp = {} -- the team's health through the turn: an item's event says its ally's health after, not the amount
	for i, u in b.team do
		hp[i] = u.hp
	end
	for _, e in events do
		local gained = e.meter - before
		before = e.meter
		-- ("hit": a scripted battle's own blocks; "glance": the Legion's hits too small to dodge; "mend": a healer's)
		if e.t == "wave" or e.t == "won" or e.t == "hit" or e.t == "glance" or e.t == "mend" then
			continue
		end
		local row: Row = {
			t = e.t,
			unit = e.unit,
			card = e.card,
			fired = e.fired,
			kept = e.kept,
			stars = e.stars,
			score = gained,
			damage = 0,
			heal = 0,
			ko = 0,
			hits = {},
			idle = e.idle,
		}
		for _, list in { e.hits or {}, e.again or {} } do
			for _, h in list do
				row.damage += h.dmg
				row.ko += if h.ko then 1 else 0
				table.insert(row.hits, h)
			end
		end
		if e.t == "item" and e.hp and e.ally then
			row.heal = e.hp - hp[e.ally]
			hp[e.ally] = e.hp
		end
		if e.heal then
			row.heal += e.heal.amount
			hp[e.heal.unit] += e.heal.amount
		end
		for _, d in e.drain or {} do
			row.heal += d.amount
			hp[d.unit] += d.amount
		end
		table.insert(out.rows, row)
		out.gain += gained
		out.damage += row.damage
		out.heal += row.heal
	end
	out.gain = math.max(0, out.gain)
	return out
end

-- The meter's gain if every press of `plan` were Perfect (the forecast's `gain`).
function RumbleRules.best(b: Battle, plan: Plan): number
	return RumbleRules.forecast(b, plan).gain
end

-- The turn's clock ran out (decision 0186): nobody on the team acts, and the Legion takes its turn. Never in a
-- scripted battle, which waits for its player.
function RumbleRules.skip(b: Battle): ({ Event }?, string?)
	if b.phase ~= "plan" or b.scripted then
		return nil, "phase"
	end
	local events: { Event } = {}
	b.set = 0 -- (nobody acted: the gauge shows no score for it)
	log(events, b, { t = "late" })
	theirs(b, events)
	return events, nil
end

-- The Legion's turn: each standing foe's hits on its target, one dodge each (gp_dodge_length), a direction for
-- a swing or arrows and a Stop for a big hit (gp_dodge). A Defence animal on Guard takes the hits meant for its
-- teammates (SHANNON's gp_guard note).
-- The animal that draws the Legion's hits: a taunting one, else a guarding Defender.
local function coverOf(team: { Unit }): number?
	local cover = nil
	for i, u in team do
		if u.hp > 0 and (u.taunt or (u.guard and u.role == "defense" and not (cover and team[cover].taunt))) then
			cover = i
		end
	end
	return cover
end

function RumbleRules.ready(b: Battle)
	local r = seeded(b, 6)
	local cover = coverOf(b.team)
	b.dodges = {}
	for j, f in b.foes do
		if f.hp > 0 then
			local target = cover or f.target
			if b.team[target].hp <= 0 then
				local standing = alive(b.team)
				target = standing[roll(r, #standing)]
			end
			for _ = 1, f.next.hits do
				local press = if f.next.kind == "stop"
					then { kind = "stop" }
					else { kind = "dir", keys = { RumbleRules.KEYS[roll(r, 4)] } }
				table.insert(b.dodges, {
					foe = j,
					unit = target,
					press = press,
					dmg = math.floor(f.dmg * f.next.mult),
					name = f.next.name,
					rush = f.next.name == RumbleRules.RUSH.name or nil,
				})
			end
		end
	end
	b.phase = "dodge"
end

-- What `u`'s Guard order does this turn (decision 0186): it parries, takes less, or rests.
function RumbleRules.parries(u: Unit): boolean
	return u.guard == true and u.role == "attack"
end
function RumbleRules.blocks(u: Unit): boolean
	return u.guard == true and u.role == "defense"
end
function RumbleRules.rests(u: Unit): boolean
	return u.guard == true and u.role == "utility"
end

-- What a hit on `u` is multiplied by this turn: Guard (more of a charger's `rush`), Ram's brace, Savage Rush's
-- opening, a thick hide.
local function stance(u: Unit, rush: boolean?): number
	return (if RumbleRules.blocks(u) then (if rush then RumbleRules.RUSH_GUARD else RumbleRules.GUARD_CUT) else 1)
		* (if u.brace then RumbleRules.BRACE else 1)
		* (if u.exposed then RumbleRules.EXPOSED else 1)
		* (if u.trait == "hide" then RumbleRules.HIDE else 1)
end

-- What the Legion's next hits take off each animal under `plan` with none of them dodged, and which animal each
-- standing foe is after: what the HUD warns of while the player plans. `fallen`: foes the plan is sure to knock out.
function RumbleRules.coming(
	b: Battle,
	plan: Plan,
	fallen: { [number]: boolean }?
): ({ [number]: number }, { [number]: number })
	local units, roar = {}, 0
	for i, u in b.team do
		units[i] = table.clone(u)
		units[i].guard, units[i].brace, units[i].exposed, units[i].taunt = nil, nil, nil, nil
	end
	for _, a in plan.acts do
		local u = units[a.unit]
		if u == nil then
			continue
		elseif a.kind == "move" then
			local m = RumbleRules.MOVES[u.role][a.move or 0]
			if m then
				u.brace, u.exposed, u.taunt = m.brace, m.exposed, m.taunt
			end
		elseif u.role == "titan" then
			roar = RumbleRules.ROAR_CUT.great
		else
			u.guard = true
		end
	end
	local cover = coverOf(units)
	local damage: { [number]: number }, targets: { [number]: number } = {}, {}
	for j, f in b.foes do
		local t = cover or f.target
		local u = units[t]
		if f.hp <= 0 or (fallen and fallen[j]) or u == nil or u.hp <= 0 then
			continue
		end
		targets[j] = t
		if f.next.hits > 0 then
			local one = f.dmg * f.next.mult * stance(u, f.next.name == RumbleRules.RUSH.name) * (1 - roar)
			damage[t] = (damage[t] or 0) + cut(one, u.def) * f.next.hits
		end
	end
	return damage, targets
end

-- Whether the Legion's queued hits are too small to be worth a dodge (QA sweep, PLAY-32): each one, landing in
-- full, takes no more than SLIGHT of its animal's health, and all of them together leave every animal standing.
-- Never in a scripted battle: the intro teaches the dodge on hits its blessed team hardly feels.
function RumbleRules.slight(b: Battle): boolean
	if b.scripted or #b.dodges == 0 then
		return false
	end
	local left: { [number]: number } = {}
	for _, d in b.dodges do
		local u = b.team[d.unit]
		if RumbleRules.parries(u) then -- (a parry is only worth something if its press is asked for)
			return false
		end
		local dmg = cut(d.dmg * stance(u, d.rush) * (1 - (b.roar or 0)), u.def)
		left[d.unit] = (left[d.unit] or u.hp) - dmg
		if dmg > u.maxHp * RumbleRules.SLIGHT or left[d.unit] <= 0 then
			return false
		end
	end
	return true
end

-- The dodges as the server judged them (`grades[k]` for `b.dodges[k]`): what each hit did. Then the next
-- turn, or the stage is lost when nobody stands (gp_lose: back to its first level). `auto`: a scripted battle's
-- own blocks and the hits too small to dodge (`slight`: a Good each), marked `auto`, left out of the level's letter
-- and costing RUMBLE!'s charge nothing.
function RumbleRules.dodge(b: Battle, grades: { Grade }, auto: boolean?): ({ Event }?, string?)
	if b.phase ~= "dodge" then
		return nil, "phase"
	end
	if #grades ~= #b.dodges then
		return nil, "grades"
	end
	for _, g in grades do
		if RumbleRules.LET[g] == nil then
			return nil, "grades"
		end
	end
	local events: { Event } = {}
	for k, d in b.dodges do
		local u, f, g = b.team[d.unit], b.foes[d.foe], grades[k]
		if u.hp <= 0 or f.hp <= 0 then
			continue
		end
		-- (the intro's own blocks let nothing through, as a Great did when they were written: QA sweep, ECO-2)
		local parried = not auto and RumbleRules.parries(u) and (g == "perfect" or g == "great")
		local let = if parried or (auto and b.scripted) then 0 else RumbleRules.LET[g]
		local raw = d.dmg * let * stance(u, d.rush) * (1 - (b.roar or 0))
		-- (the intro's team cannot fall: a hit leaves its last point of health)
		local most = if b.scripted and b.scripted.immortal then u.hp - 1 else u.hp
		local dmg = if raw > 0 then math.min(most, cut(raw, u.def)) else 0
		-- the Spectral coat (QA sweep, ECO-11): once a level, a hit that would knock it out leaves it on 1 health
		local spared = u.spectral and not u.spared and dmg >= u.hp and u.hp > 1
		if spared then
			dmg, u.spared = u.hp - 1, true
		end
		u.hp -= dmg
		b.fell = b.fell or u.hp <= 0
		local e: Event = { t = "hit", foe = d.foe, unit = d.unit, grade = g, dmg = dmg, name = d.name, auto = auto }
		e.spared = spared or nil
		e.guard = RumbleRules.blocks(u) or nil -- (the play-by-play says the Guard halved it)
		e.parry = parried or nil
		e.rush = d.rush
		if dmg > 0 and u.trait == "thorns" and g ~= "perfect" then -- (a Perfect hits back anyway: one, not both)
			e.back, e.thorns = strike(b, d.foe, u.dmg * RumbleRules.THORNS, true), true
		end
		if g == "perfect" or parried then
			if g == "perfect" then
				fill(b, RumbleRules.FILL.dodge, true)
			end
			-- a parry hits back as hard as the Attacker's free move (decision 0188)
			local back = if parried
				then RumbleRules.moveDamage(u, 1)
				else u.dmg * RumbleRules.HIT_BACK * (if RumbleRules.blocks(u) then RumbleRules.REFLECT else 1)
			e.back = strike(b, d.foe, back, true)
		elseif g ~= "great" and let > 0 and not auto then -- let through (a Good half): RUMBLE!'s charge falls, on Guard too
			b.rumble *= 1 - RumbleRules.LOSE.hit * let
		end
		if not auto then
			table.insert(b.pays, RumbleRules.pay(g))
			streak(b, g)
		end
		log(events, b, e)
	end
	b.dodges = {}
	if #alive(b.team) == 0 then
		log(events, b, { t = "lost", level = b.level })
		b.phase = "lost"
		return events, nil
	end
	onward(b, events) -- a hit back may fell a wave's last foe
	if b.phase == "dodge" then
		begin(b)
	end
	return events, nil
end

-- After a won level: the cards picked from the offer (1 to PICKS of their ids, none when it is empty) join the
-- hand and the next level begins (gp_hand: the hand carries over between the levels of a stage). Or, in place of
-- cards, `boon` (decisions 0173 and 0186): "heal" gives every animal BOON_HEAL of its health back, the fallen too.
function RumbleRules.pick(b: Battle, ids: { number }, boon: string?): (boolean, string?)
	if b.phase ~= "pick" then
		return false, "phase"
	end
	if boon ~= nil then
		if boon ~= "heal" or b.scripted then
			return false, "boon"
		elseif #ids > 0 then
			return false, "count"
		end
	elseif #ids > RumbleRules.PICKS or (#ids < 1 and #b.offer > 0) then -- no offer (the hand holds the deck): go on
		return false, "count"
	end
	local chosen, picked = {}, {}
	for _, id in ids do
		local found = nil
		for _, c in b.offer do
			if c.id == id and not chosen[id] then
				found = c
			end
		end
		if found == nil then
			return false, "card"
		end
		chosen[id] = true
		table.insert(picked, found)
	end
	for _, c in picked do -- only now: a refused pick leaves the hand as it was (QA sweep, SRV-1)
		table.insert(b.hand, c)
	end
	if boon == "heal" then
		for _, u in b.team do
			u.hp = math.min(u.maxHp, u.hp + math.ceil(u.maxHp * RumbleRules.BOON_HEAL))
		end
	end
	if b.level >= RumbleRules.LEVELS then -- only the tower picks after a boss: on to the next region, as hurt as it is
		b.stage += 1
		level(b, 1)
	else
		level(b, b.level + 1)
	end
	return true, nil
end

-- After a lost stage, or a cleared one: from its first level again.
function RumbleRules.restart(b: Battle): (boolean, string?)
	if b.phase ~= "lost" and b.phase ~= "cleared" then
		return false, "phase"
	end
	b.seed = b.seed % 2147483000 + 7
	stage(b)
	return true, nil
end

-- The server judges the presses (decision 0168, batch 3; QA sweep, SRV-6 and SRV-2) --------------------------------
-- A press phase (a turn's presses, or the Legion's dodges) is a list of rings. The client tells the server when it
-- opens each ring and every key as it goes down, each with the time on the clock the two share; the server believes
-- a time only as far back from its arrival as that player's measured delay allows (`believed`), and grades by its
-- own schedule: a ring opens no sooner than `gap` after the one before ended, a ring nobody pressed runs its full
-- length, and the phase is not over until its last ring is (`finish`: the clock on a turn). The client runs the same
-- functions on its own times to show a grade at once.

-- How far back from its arrival a press's timestamp is believed for a player whose measured round trip is `ping`.
function RumbleRules.allowance(ping: number): number
	local t = RumbleRules.TIMING
	return math.min(t.lag, (if ping == ping then math.max(0, ping) else 0) / 2 + t.jitter)
end

-- When the server takes a press to have been made: the client's `claim`, but never later than its `arrival` (no time
-- that has not passed on the server's clock) and never more than the allowance before it (a claimed delay buys
-- nothing past the delay the server measured).
function RumbleRules.believed(claim: number, arrival: number, ping: number): number
	if claim ~= claim then
		return arrival
	end
	return math.clamp(claim, arrival - RumbleRules.allowance(ping), arrival)
end

export type Ring = {
	seg: number, -- its segment of `presses` (a dodge: its place in `b.dodges`)
	kind: string, -- "timed" (a Tap, a Stop, a dodge) | "combo" | "mash"
	want: string?, -- a timed ring's key: "press" or a direction
	keys: { string }?, -- a combo's arrows
	mark: number, -- a timed ring's mark, seconds after it opens
	wide: number, -- a timed ring's windows times this
	need: number?, -- a power card's ring: the chain its card needs, or none of its rings run
	chains: boolean, -- a press that is not a Miss adds to the chain
	rumble: boolean?, -- RUMBLE!'s mash: its count is the turn's `mash`
}
export type Judging = {
	rings: { Ring },
	again: boolean, -- a scripted battle's lessons: a ring left alone, or missed, may open again (`again`)
	tries: { [number]: number }, -- by ring, how many times it has opened when more than once after a Miss
	grades: { [number]: Grade }, -- by ring, once it has closed (none for a wasted card's rings)
	fires: { [number]: boolean }, -- by segment, once the chain decided whether its card fires
	chain: number,
	mash: number,
	done: number, -- every ring up to this one is closed
	free: number, -- the earliest the next ring may open
	at: number, -- the ring open now (0: none)
	start: number,
	count: number, -- the open ring's keys so far: a combo's right ones, a mash's presses
	touched: boolean, -- a key came for the open ring
	idle: number, -- the last ring, if it ran out with nothing pressed (0: it did not)
}

-- The rings of a turn's presses (`presses`), in order.
function RumbleRules.rings(segs: { Segment }): { Ring }
	local out: { Ring } = {}
	for s, seg in segs do
		for _, p in seg.presses do
			local timed = p.kind == "tap" or p.kind == "stop"
			table.insert(out, {
				seg = s,
				kind = if timed then "timed" else p.kind,
				want = if timed or p.kind == "hold" then "press" else nil,
				keys = p.keys,
				mark = if p.kind == "stop" or p.kind == "hold" then RumbleRules.MARK.stop else RumbleRules.MARK.tap,
				wide = 1,
				need = if seg.kind == "power" then seg.need else nil,
				chains = seg.kind ~= "rumble",
				rumble = seg.kind == "rumble" or nil,
			})
		end
	end
	return out
end

-- The rings of the Legion's turn: one for each of `b.dodges`, an arrow or BLOCK! (the Stop's mark), as wide as the
-- animal hit is quick and the Smoke Gourd makes it.
function RumbleRules.dodgeRings(b: Battle): { Ring }
	local out: { Ring } = {}
	for k, d in b.dodges do
		local block = d.press.kind == "stop"
		table.insert(out, {
			seg = k,
			kind = "timed",
			want = if block then "press" else (d.press.keys :: { string })[1],
			mark = if block then RumbleRules.MARK.stop else RumbleRules.MARK.tap,
			wide = b.team[d.unit].wide
				* (if b.team[d.unit].trait == "nimble" then RumbleRules.NIMBLE else 1)
				* (if b.smoke then RumbleRules.SMOKE else 1),
			chains = false,
		})
	end
	return out
end

-- A phase of `rings` that opened at `t0`. `again`: a scripted battle's.
function RumbleRules.judging(rings: { Ring }, t0: number, again: boolean?): Judging
	return {
		rings = rings,
		again = again == true,
		tries = {},
		grades = {},
		fires = {},
		chain = 0,
		mash = 0,
		done = 0,
		free = t0,
		at = 0,
		start = 0,
		count = 0,
		touched = false,
		idle = 0,
	}
end

-- How long a ring runs when nothing closes it sooner.
local function length(ring: Ring): number
	return if ring.kind == "mash"
		then RumbleRules.MASH_SECONDS
		elseif ring.kind == "combo" then RumbleRules.COMBO_SECONDS.good
		else ring.mark + RumbleRules.WINDOW.good * ring.wide / 1000
end

-- The open ring closes with `grade` at time `at`.
local function shut(J: Judging, grade: Grade, at: number): Grade
	local ring = J.rings[J.at]
	J.grades[J.at] = grade
	if ring.chains and grade ~= "miss" then
		J.chain += 1
	end
	if ring.rumble then
		J.mash = J.count
	end
	J.done, J.at, J.free = J.at, 0, at + RumbleRules.TIMING.gap
	return grade
end

-- The open ring runs out: a Miss, or a mash's grade for its presses.
local function ranOut(J: Judging)
	local ring = J.rings[J.at]
	J.idle = if J.touched then 0 else J.at
	shut(J, if ring.kind == "mash" then RumbleRules.mashGrade(J.count) else "miss", J.start + length(ring))
end

-- Every ring from the last closed one to ring `upto` goes by unopened: each that runs is a Miss and takes its gap
-- and its full length (a wasted card's rings do not run and take no time). Returns the earliest the ring after may
-- open; `commit` writes it down.
local function pass(J: Judging, upto: number, commit: boolean): number
	local free = J.free
	for i = J.done + 1, upto do
		local ring = J.rings[i]
		local fires = J.fires[ring.seg]
		if fires == nil then -- (a Miss adds nothing to the chain: it stands as it is for every ring passed)
			fires = ring.need == nil or J.chain >= ring.need
		end
		if fires then
			free += length(ring) + RumbleRules.TIMING.gap
		end
		if commit then
			J.fires[ring.seg] = fires
			J.grades[i] = if fires then "miss" else nil
			if fires and ring.rumble then
				J.mash = 0
			end
		end
	end
	if commit then
		J.done, J.free, J.idle = math.max(J.done, upto), free, 0
	end
	return free
end

-- Time has moved to `now`: the open ring closes if it has run out.
function RumbleRules.settle(J: Judging, now: number)
	if J.at ~= 0 and now > J.start + length(J.rings[J.at]) then
		ranOut(J)
	end
end

-- Whether ring `n`, the last one closed, may open again: only in a scripted battle (the intro's lessons), when it ran
-- out with nothing pressed (a lesson waits for its player), or when it closed with a Miss and has not yet opened
-- LESSON_TRIES times (QA sweep, PLAY-9: one wrong arrow was the whole COMBO lesson).
RumbleRules.LESSON_TRIES = 3
function RumbleRules.again(J: Judging, n: number): boolean
	return J.again
		and J.at == 0
		and n == J.done
		and (n == J.idle or (J.grades[n] == "miss" and (J.tries[n] or 1) < RumbleRules.LESSON_TRIES))
end

-- Ring `n` opens at `at`. Returns when the rules take it to have opened (never before `free`), or nil when it may
-- not open: it is open or closed already, there is no such ring, or it is a card's whose chain was not reached. A
-- ring opened over one still running ends that one as it stands, at its full length, and any ring skipped is a Miss
-- at its full length. A scripted battle's last ring may open again (`again`).
function RumbleRules.open(J: Judging, n: number, at: number): number?
	RumbleRules.settle(J, at)
	local ring = J.rings[n]
	if ring == nil or (J.at ~= 0 and n <= J.at) then
		return nil
	end
	if J.at ~= 0 then
		ranOut(J)
		J.idle = 0 -- (given up for a later ring: it does not come round again)
	end
	if n <= J.done then
		if not RumbleRules.again(J, n) then
			return nil
		elseif n ~= J.idle then
			J.tries[n] = (J.tries[n] or 1) + 1
		end
		J.grades[n] = nil
	else
		pass(J, n - 1, true)
		local fires = ring.need == nil or J.chain >= ring.need
		if J.fires[ring.seg] == nil then
			J.fires[ring.seg] = fires
		end
		if not J.fires[ring.seg] then
			return nil
		end
	end
	J.at, J.start, J.count, J.touched, J.idle = n, math.max(at, J.free), 0, false, 0
	return J.start
end

local ARROWS = { up = true, down = true, left = true, right = true }

-- Key `key` ("press" or a direction) went down at `at` for ring `n`. Returns the ring's grade when the key closed
-- it, else nil: the ring is still open, or the key was dropped (not for the open ring, before it opened, in a timed
-- ring's first moment, or after it ran out).
function RumbleRules.input(J: Judging, n: number, key: string, at: number): Grade?
	RumbleRules.settle(J, at)
	-- (no key: only the clock moved)
	if J.at == 0 or n ~= J.at or not (key == "press" or key == "release" or ARROWS[key]) then
		return nil
	end
	local ring, s = J.rings[n], at - J.start
	J.touched = true
	if s < 0 then
		return nil
	elseif ring.kind == "hold" then
		-- the ring's clock starts when the key goes down (`count` 1: held) and is judged as it comes up
		if key == "press" and J.count == 0 then
			J.start, J.count = at, 1
		elseif key == "release" and J.count == 1 then
			return shut(J, RumbleRules.judge((s - ring.mark) * 1000, ring.wide), at)
		end
		return nil
	elseif key == "release" then -- (nothing else is held)
		return nil
	elseif ring.kind == "mash" then
		J.count += if key == "press" then 1 else 0
		return nil
	elseif ring.kind == "combo" then
		local keys = ring.keys :: { string }
		if not ARROWS[key] then
			return nil
		elseif key ~= keys[J.count + 1] then
			return shut(J, "miss", at)
		end
		J.count += 1
		return if J.count >= #keys then shut(J, RumbleRules.comboGrade(s), at) else nil
	end
	local opens = ring.mark - RumbleRules.WINDOW.good * ring.wide / 1000 -- when its Good window does
	if s < math.min(RumbleRules.TIMING.early, math.max(0, opens)) then
		return nil
	elseif key == ring.want then
		return shut(J, RumbleRules.judge((s - ring.mark) * 1000, ring.wide), at)
	elseif ARROWS[key] then -- the wrong way (or a direction when a press was wanted)
		return shut(J, "miss", at)
	end
	return nil
end

-- The phase is over at `now`: every press's grade in order, as `resolve` and `dodge` take them (none for a wasted
-- card's rings), and RUMBLE!'s mash. Nil and "early" while a ring is still running, or while the rings never opened
-- would still be (each a Miss at its full length): a turn cannot be answered sooner than its presses take. A
-- refusal changes nothing.
function RumbleRules.finish(J: Judging, now: number): ({ p: { Grade }, mash: number }?, string?)
	RumbleRules.settle(J, now)
	if J.at ~= 0 or now < pass(J, #J.rings, false) - RumbleRules.TIMING.gap then
		return nil, "early"
	end
	pass(J, #J.rings, true)
	local p = {}
	for i = 1, #J.rings do
		if J.grades[i] then
			table.insert(p, J.grades[i])
		end
	end
	return { p = p, mash = J.mash }, nil
end

-- The client's own judging takes the server's grade for closed ring `n` (the chain with it), so the card that comes
-- next fires or not as the server will have it. Nothing for a ring still open or not judged here.
function RumbleRules.amend(J: Judging, n: number, grade: Grade)
	local was = J.grades[n]
	if was == nil or n == J.at or RumbleRules.PAY[grade] == nil then
		return
	end
	if J.rings[n].chains then
		J.chain += (if grade ~= "miss" then 1 else 0) - (if was ~= "miss" then 1 else 0)
	end
	J.grades[n] = grade
end

-- The battle as its player's client may have it (QA sweep, SRV-6, SRV-14 and RUM-25): no seed, no deck (the cards
-- not dealt yet), none of the level's coming waves but how many there are, and nothing the screen never reads
-- (`pays`, `start`, `began`). `check`, `presses`, `reach`, `combos` and `forecast` work on it as on the battle.
function RumbleRules.public(b: Battle): any
	local out = table.clone(b) :: any
	out.seed, out.deck, out.pays, out.start, out.began = 0, {}, {}, {}, nil
	out.waves = table.create(#b.waves, {})
	return out
end

return RumbleRules
