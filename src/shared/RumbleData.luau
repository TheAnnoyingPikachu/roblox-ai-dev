--!strict
-- The data of Rumble Turns that other modules read: the levels and regions, the foes' needs, the items, twists and
-- traits, the cards' kinds, RUMBLE!'s charge steps, and an animal's battle numbers (`unit`) with the War Map's odds
-- that are built on them (decisions 0161 to 0188). A leaf: it requires none of the combat, the campaign or the save
-- modules, so a screen or a save check can read it without loading the battle engine. RumbleRules re-exports every
-- name here, so what it did still works through it. Every number is a draft.

local BattleRules = require("./BattleRules")
local StationConfig = require("./StationConfig")
local StationRules = require("./StationRules")

local RumbleData = {}

type Owned = StationRules.Owned
export type Card = { id: number, suit: string, stars: number, move: string? } -- a move card: suit "move", stars 1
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
-- The daily bounty's battle (decision 0174): the one level `level` of the stage, then "cleared", under `twist` (one
-- of TWISTS). `day` is the UTC day it is the bounty of.
export type Bounty = { day: number, level: number, twist: string }

-- The chain a card needs (gp_numbers); what it costs, sells for and hits for are RumbleRules'.
RumbleData.CHAIN = { 3, 6, 9 }
RumbleData.SUITS = { "attack", "defense", "utility" }
-- The test deck (gp_starter's three ★ of each suit is the game's; this one lets every star be tried).
RumbleData.DECK = { 1, 1, 2, 3 } -- the stars of each suit's cards
RumbleData.HAND_START, RumbleData.OFFER, RumbleData.PICKS = 4, 4, 2 -- gp_hand

-- Each animal level (StationRules.animalLevel) is this much more hit and health here, on top of its stats: a stat
-- level buys less and less, so without it most of the training changed nothing in a battle (decision 0188).
RumbleData.LEVEL_BONUS = 0.02
-- The animal level each region asks for, as the War Map says it: what a team of rare animals pressing Great clears
-- it at (the spec holds the foes to it). Region 2's is a new player's commons, before the first Titan.
RumbleData.NEEDS = { 0, 4, 8, 12, 16, 20, 25, 30, 36, 42 }
-- The War Drums (QA sweep, ECO-11; a draft): a stage starts with DRUMS points of RUMBLE!'s charge for each percent
-- of the upgrade over 100 (`headStart`: 5 to 25 of the 100 it needs).
RumbleData.DRUMS = 0.5

-- FULL is the charge RUMBLE! needs.
RumbleData.FULL = 100

-- RUMBLE! (SHANNON, 2026-12-07: it unlocks from the running points): ready at FULL charge, and a charge kept
-- past it makes RUMBLE! stronger by `power`; at the last the standing Titan joins with its ★★★. The steps ask the
-- points decision 0164's slower meter did (S 100, SS 128 ... ZZZ 500).
RumbleData.CHARGE = {
	{ at = 100, power = 1 },
	{ at = 130, power = 1.3 },
	{ at = 165, power = 1.6 },
	{ at = 250, power = 2.2 },
	{ at = 365, power = 2.6 },
	{ at = 500, power = 3, titan = true },
} :: { { at: number, power: number, titan: boolean? } }

-- RUMBLE!'s charge at a stage's start for War Drums at `charge` percent (StationProgress.value's, 100 with none).
function RumbleData.headStart(charge: number): number
	return math.max(0, charge - 100) * RumbleData.DRUMS
end

-- The daily bounty's twists (decision 0174): the foes' health (`hp`) or hits (`dmg`) times this, or the stamina that
-- comes back a turn (`gain`).
RumbleData.TWISTS = {
	iron = { name = "Iron Legion", about = "Enemies have half again as much health", hp = 1.5 },
	fury = { name = "Fury", about = "Enemies hit 40% harder", dmg = 1.4 },
	drought = { name = "Drought", about = "Only 1 stamina comes back a turn", gain = 1 },
} :: { [string]: { name: string, about: string, hp: number?, dmg: number?, gain: number? } }

-- Traits (decision 0177): one for every version of every animal, read from its species or variant, never saved.
-- `HUNTER`, `AMBUSH` and `BREAKER` multiply what its moves and cards deal (not a combo's or RUMBLE!'s joint hit).
-- Small on purpose: the wall of regions 8 to 10 (ECO-2) moves with the team's strength.
RumbleData.HUNTER, RumbleData.AMBUSH, RumbleData.BREAKER = 1.15, 1.1, 1.1
RumbleData.HIDE, RumbleData.NIMBLE = 0.92, 1.2
RumbleData.THORNS, RumbleData.WIND, RumbleData.LEECH = 0.2, 0.02, 0.08 -- THORNS: times the animal's damage
local function pct(share: number): number
	return math.floor(share * 100 + 0.5)
end
RumbleData.TRAITS = {
	hunter = { name = "Hunter", about = `Hits enemies under half health {pct(RumbleData.HUNTER - 1)}% harder` },
	ambusher = { name = "Ambusher", about = `Hits enemies at full health {pct(RumbleData.AMBUSH - 1)}% harder` },
	breaker = {
		name = "Breaker",
		about = `Goes through armour, and hits ELITE and BOSS enemies {pct(RumbleData.BREAKER - 1)}% harder`,
	},
	hide = { name = "Thick Hide", about = `Takes {pct(1 - RumbleData.HIDE)}% less damage` },
	nimble = { name = "Nimble", about = `Its dodges are {pct(RumbleData.NIMBLE - 1)}% easier to time` },
	thorns = { name = "Thorns", about = "When a hit hurts it, it hits back" },
	wind = { name = "Second Wind", about = `Gets back {pct(RumbleData.WIND)}% of its health after each turn` },
	leech = { name = "Life Drain", about = `Heals itself by {pct(RumbleData.LEECH)}% of the damage its moves deal` },
} :: { [string]: { name: string, about: string } }
-- By species id (its plain version) and variant id (a spec checks that none is missing). A Titan never heals
-- itself (Second Wind, Life Drain): its health is so large that it outlasted whole waves alone.
RumbleData.TRAIT_OF = {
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

function RumbleData.traitOf(s: string, v: string?): string?
	return RumbleData.TRAIT_OF[v or s] or RumbleData.TRAIT_OF[s]
end

-- The press each class's moves ask for (gp_qtes).
RumbleData.PRESS = { attack = "tap", defense = "stop", utility = "combo", titan = "mash" } :: { [string]: string }
-- The move cards' ids; their numbers are RumbleRules' MOVE_CARDS.
RumbleData.MOVE_DECK = { "sweep", "double", "drain" }

-- A card's kind, as a save counts the cards a player owns (decision 0167 F): its suit's letter and its stars ("a1"
-- to "u3"), or a move card's id.
RumbleData.CARD_KINDS = {} :: { string }
local OF_KIND: { [string]: { suit: string, stars: number, move: string? } } = {}
local TEST_DECK: { string } = {}
for _, suit in RumbleData.SUITS do
	for stars = 1, #RumbleData.CHAIN do
		local kind = string.sub(suit, 1, 1) .. stars
		table.insert(RumbleData.CARD_KINDS, kind)
		OF_KIND[kind] = { suit = suit, stars = stars }
	end
	for _, stars in RumbleData.DECK do
		table.insert(TEST_DECK, string.sub(suit, 1, 1) .. stars)
	end
end
for _, move in RumbleData.MOVE_DECK do
	table.insert(RumbleData.CARD_KINDS, move)
	table.insert(TEST_DECK, move)
	OF_KIND[move] = { suit = "move", stars = 1, move = move }
end
-- Read by RumbleRules' `new`: the kinds' cards, and the test deck's kinds.
RumbleData.OF_KIND, RumbleData.TEST_DECK = OF_KIND, TEST_DECK
function RumbleData.kindOf(c: Card): string
	return c.move or (string.sub(c.suit, 1, 1) .. c.stars)
end
-- A card of kind `kind` (in no deck: its id is 0), for showing a chest's cards; nil for an unknown kind.
function RumbleData.ofKind(kind: string): Card?
	local of = OF_KIND[kind]
	return if of then { id = 0, suit = of.suit, stars = of.stars, move = of.move } else nil
end

-- Items (gp_item_*): two slots filled before a stage, one use each a level; an animal uses one on top of its
-- attack or Guard, before it (decision 0164: "Yes, all three").
RumbleData.ITEMS = {
	feather = { name = "Revive Feather", about = "A fallen animal gets back up at half health" },
	pods = { name = "Acacia Pods", about = "Heals an animal by 30% of its health" },
	gourd = { name = "Smoke Gourd", about = "Wider dodge windows on the Legion's turn" },
	horn = { name = "War Horn", about = "This turn's cards need 2 fewer in the chain" },
} :: { [string]: { name: string, about: string } }

-- Levels in a stage.
RumbleData.LEVELS = 10
-- The campaign (decision 0166): ten stages, a region of the War Map each (LevelRules.STAGE_NAMES names them), every
-- one ten levels of WAVES. `pools`: the foes of its levels 1 to 3, 4 to 6 and 7 to 10 (the last one given serves the
-- rest). `elites`: who leads the last wave of levels 4 to 9, else a foe of the pool does. `boss` ends level 10
-- (decision 0167 B: nine bosses, so the Ogre Commander leads regions 5 and 8). `ease`: its foes' health and hits
-- times this (decision 0167 D: regions 1 to 3 are softer). `campaign`: times this as well, in a campaign battle only
-- (decision 0188: what makes each region ask for the animal level in NEEDS; the spec holds them there. Regions 1 and
-- 2 are a new player's, three animals and no Titan yet, so they are hardly raised). The admin
-- test sizes foes from the team, so it is left as it was. Each region's trick (decision 0166) is not built.
export type Stage = { pools: { { string } }, elites: { string }?, boss: string, ease: number?, campaign: number? }
RumbleData.STAGES = {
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

-- The battle number of level `level` of stage `stage`: the wave of the same number's on the War Map.
function RumbleData.number(stage: number, level: number): number
	return (stage - 1) * RumbleData.LEVELS + level
end

-- How a campaign region looks for `team` (the fighters, the Titan among them), for the War Map's colour: "easy",
-- "even" or "hard". The team's summed damage and health (Defence counted as the health it saves, its animals' levels
-- in) against as many rare animals at the level the region asks for (NEEDS; three in regions 1 and 2, before the
-- first Titan, else all four): rarer animals read easier at the same
-- level. A region that asks for none is easy. It is a hint, not a gate.
RumbleData.ODDS = { even = 0.93, easy = 1.15 }
RumbleData.REFERENCE = { "lion", "rhino", "flamingo", "elephant" }
local function strength(team: { Owned }): number
	local ours, hits = 0, 0
	for _, a in team do
		local u = RumbleData.unit(a)
		ours += u.maxHp * (1 + u.def / BattleRules.DEF_HALF)
		hits += u.dmg
	end
	return math.sqrt(hits * ours)
end

-- The team's animal level as the War Map says it: its fighters' levels averaged, rounded down.
function RumbleData.teamLevel(team: { Owned }): number
	local sum = 0
	for _, a in team do
		sum += StationRules.animalLevel(a)
	end
	return sum // math.max(1, #team)
end

function RumbleData.odds(team: { Owned }, stage: number): string
	local need = RumbleData.NEEDS[stage]
	if #team == 0 then
		return "hard"
	elseif need == 0 then
		return "easy"
	end
	local rare = {}
	for k, s in RumbleData.REFERENCE do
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
	return if match >= RumbleData.ODDS.easy then "easy" elseif match >= RumbleData.ODDS.even then "even" else "hard"
end

-- An animal's battle numbers: health, damage and Defence as in a wave fight (BattleRules.fighter); Speed
-- widens its dodges and Mana strengthens its cards (gp_stats). `titan`: it is the team's Titan.
function RumbleData.unit(animal: Owned, titan: boolean?): Unit
	local f = BattleRules.fighter(animal, 1, 1)
	local sp = StationConfig.species(animal.s)
	local speed, mana = StationRules.stat(animal, "speed"), StationRules.stat(animal, "mana")
	local grown = 1 + RumbleData.LEVEL_BONUS * StationRules.animalLevel(animal)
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
		trait = RumbleData.traitOf(animal.s, animal.v),
	}
end

return RumbleData
