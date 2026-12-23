--!strict
-- Game 7 "Animal Stations" data (decisions 0019 to 0041): stats and stat levels, roles, groups,
-- the small African beta pool with its variants, the Titan, eggs and training stations, and the
-- Hexbound, the enemies of the waves. Every species has a basic version (never above epic; the
-- Titan is legendary) and rare variants (legendary or mythic). A variant is a drop of its own in
-- the eggs that list it (`Egg.rare`, decision 0056), rarer than any basic animal. Looks for art:
-- docs/game-design/game7-animals.md and game7-enemies.md.
-- Draft values; balance comes later. Pure data, no Roblox APIs.

local StationConfig = {}

export type Stat = "speed" | "strength" | "stamina" | "mana" | "health" | "defence"
export type Stats = {
	speed: number,
	strength: number,
	stamina: number,
	mana: number,
	health: number,
	defence: number,
}
-- tier: its rarity (decision 0110: set by its power, `RARITY_FLOOR`); mult: its stats are the species' x mult,
-- and its twist stat gains TWIST_PER x mult more; exclusive: no egg ever drops it (decision 0117: Robux and beta
-- rewards only)
export type Variant = { id: string, name: string, tier: string, twist: Stat, mult: number, exclusive: boolean? }
export type Species = {
	id: string,
	name: string,
	role: string, -- "attack" | "defense" | "utility" | "titan"
	group: string, -- "pack" | "solitary"
	rarity: string,
	stats: Stats,
	variants: { Variant },
}
-- An enemy of the waves (decision 0040): the same six stats, role and group as an animal, so
-- BattleRules fights it the same way, but never hatched, owned, saved or found in an egg.
export type Foe = {
	id: string,
	name: string,
	kind: string, -- "knight" | "archer" | "mage" | "ogre" | "golem" | "cavalry" | "dragon"
	model: string, -- the asset that shows it ("foe_<kind>[_<word>]_forge", decision 0104)
	size: number?, -- scaled by this (default 1; the stronger ones stand bigger, and a dragon's wings must still
	-- pass the arena gate, 42 studs wide: Arena.luau) ...
	tint: { number }?, -- ... and tinted this colour, r g b 0 to 255 (default: as built)
	role: string, -- "attack" | "defense" | "utility"
	group: string, -- "pack" | "solitary"
	stats: Stats, -- before the wave's scaling
	from: number?, -- the first wave it can appear in the normal line (nil: never)
	boss: number?, -- the first wave it can be the dragon that ends a boss wave (nil: never)
	minion: boolean?, -- a swarm's minion (decision 0101): never drawn as a regular
	ability: string?, -- "revive": its power attack raises fallen allies (decision 0104); "sweep": it strikes the
	-- whole team (decision 0105)
	about: string?, -- one line on the card under the cursor in a fight: what it is and how to beat it (STATION-166)
}
export type Odds = { id: string, bp: number } -- bp: basis points, an egg's odds sum to 10000
export type Rare = { s: string, v: string, ppm: number } -- a variant as a drop of its own: ppm of the egg's hatches
-- wave: the best wave that unlocks it (nil = from the start; decision 0132); xp: player XP
-- for buying it; hatch: seconds it sits in the ranch's hatchery before it opens (decision 0036,
-- draft numbers); odds: its basic animals; rare: its variants, rolled first (decision 0056)
export type Egg = {
	id: string,
	name: string,
	price: number,
	xp: number,
	hatch: number,
	wave: number?, -- the best wave that unlocks it (decision 0132: back to waves; the player level is for show)
	odds: { Odds },
	rare: { Rare },
	only: boolean?, -- variants only (decision 0110): its `rare` drops add up to a million, `odds` is empty
	coat: string?, -- its signature coat: COAT_TIMES (or `times`) as likely
	times: number?,
	always: boolean?, -- every hatch has a coat (the coats' odds scaled to a million)
	secret: boolean?, -- never sold nor listed (SECRET_EGGS, decision 0182)
	gamble: boolean?, -- the Golden Egg (decision 0137): every animal at a small chance, open early and dear; not a step on the ladder
}
export type Coat = {
	id: string,
	name: string,
	ppm: number,
	all: number?,
	stat: Stat?,
	pct: number?,
	xp: number?,
	charged: boolean?,
	spectral: boolean?,
}
export type Station = { id: string, name: string, stat: Stat }

-- Each stat has one job in a wave fight (decision 0032, BattleRules): Speed is attack speed,
-- Strength damage, Stamina the rest between attacks, Mana the charge towards the power attack,
-- Health HP and Defence cuts incoming damage.
StationConfig.STATS = { "speed", "strength", "stamina", "mana", "health", "defence" } :: { Stat }
StationConfig.STAT_MIN, StationConfig.STAT_MAX = 1, 1000 -- limits of a version's (level 0) stat

-- Stat levels (decisions 0029, 0123): training raises a stat's level, 0 to MAX_LEVEL. Levels 1 to STAR_FROM
-- are the levels; the STAR_FROM above it are star levels (shown as stars). A stat's value is its species value
-- x its level's multiplier (`StationRules.grown`): 3x at STAR_FROM, most of it by level 50, and STAR_PCT more
-- percent of the species value for every star, so a stat at MAX_LEVEL is 5.6x (almost twice level 70's).
StationConfig.MAX_LEVEL = 140
StationConfig.STAR_FROM = 70
StationConfig.STAR_PCT = 260 -- percent of the species value the 70 stars add together
-- Training time (decisions 0032, 0123): every level takes a little longer than the one before. Level 1 takes
-- LEVEL_FIRST seconds, growing by the same factor each level to LEVEL_MID_SECONDS at LEVEL_MID, then to
-- LEVEL_TOP_SECONDS at STAR_FROM: about 4.6 days for a stat from 0 to 70. A star level takes STAR_FIRST
-- seconds, growing to STAR_LAST at MAX_LEVEL: about 91 days more for all 70 stars.
StationConfig.LEVEL_FIRST = 120
StationConfig.LEVEL_MID, StationConfig.LEVEL_MID_SECONDS = 60, 3 * 3600
StationConfig.LEVEL_TOP_SECONDS = 12 * 3600
StationConfig.STAR_FIRST, StationConfig.STAR_LAST = 27 * 3600, 36 * 3600
-- Base stats (decisions 0030, 0032): on hatch every stat starts at a level from 1 to BASE_MAX,
-- each higher number a little less likely. A BASE_MAX has weight BASE_TOP and every level below
-- it BASE_STEP more, out of 630: a 15 is 7 in 630 = 1 in 90, a 1 is 77 in 630 (about 1 in 8).
-- JACKPOT_PPM is the chance that one stat hatches at MAX_LEVEL instead.
StationConfig.BASE_MAX = 15
StationConfig.BASE_TOP, StationConfig.BASE_STEP = 7, 5
StationConfig.JACKPOT_PPM = 100 -- 1 in 10,000 hatches
-- Coats (decisions 0058, 0110): any hatch, of any animal or variant, can come out in one coat, rolled after
-- the animal: `ppm` hatches in a million, `times` as often from an egg whose signature coat it is (`Egg.coat`).
-- `all` adds that percent to every stat, `stat` and `pct` to one, rounded up, so even a stat of 8 gains 1.
-- `xp`: the player gains that percent more XP from a wave it fights in (up to COAT_XP_MAX of them count).
-- `charged`: its power meter starts each fight CHARGED_START full. `spectral`: once a fight, a blow that
-- would knock it out leaves it at 1 HP. Rarest first; the rainbow coat of decision 0058 is one of them.
-- In Rumble Turns (QA sweep, ECO-11): `charged` is one more stamina as each level begins, `spectral` holds once a
-- level (RumbleRules).
StationConfig.COATS = {
	{ id = "prismatic", name = "Prismatic", ppm = 100, all = 30 },
	{ id = "spectral", name = "Spectral", ppm = 400, spectral = true },
	{ id = "galaxy", name = "Galaxy", ppm = 1000, stat = "mana", pct = 12, charged = true },
	{ id = "gilded", name = "Gilded", ppm = 1000, xp = 25 },
	{ id = "rainbow", name = "Rainbow", ppm = 2000, all = 5 },
	{ id = "ember", name = "Ember", ppm = 2500, stat = "strength", pct = 12 },
	{ id = "frost", name = "Frost", ppm = 2500, stat = "health", pct = 12 },
	{ id = "storm", name = "Storm", ppm = 2500, stat = "speed", pct = 12 },
	{ id = "obsidian", name = "Obsidian", ppm = 2500, stat = "defence", pct = 12 },
	{ id = "verdant", name = "Verdant", ppm = 2500, stat = "stamina", pct = 12 },
} :: { Coat }
StationConfig.COAT_TIMES = 5 -- an egg's signature coat is this many times as likely
StationConfig.COAT_XP_MAX = 3
StationConfig.CHARGED_START = 0.25
-- Player XP comes from everything the player does (decision 0032). Built so far: hatching (each
-- egg's `xp`) and every stat level a creature gains in training. Waves, the login tracks and
-- gear will add theirs when they exist.
StationConfig.XP_STAT_LEVEL = 5 -- the least a stat level pays
-- a stat level pays one XP for every XP_TRAIN_SECONDS it takes to train (decision 0132), at least XP_STAT_LEVEL
StationConfig.XP_TRAIN_SECONDS = 600

StationConfig.BASIC_RARITIES = { "common", "uncommon", "rare" }
StationConfig.RARITIES =
	{ "common", "uncommon", "rare", "epic", "legendary", "mythic", "divine", "celestial", "secret", "eternal" }
-- Rarity by power (decision 0110): a version's rarity is the band its stat total falls in (a Titan's band
-- is TITAN_BAND times wider). "secret" is kept for animals that are not ranked by power; none yet. "eternal"
-- (decision 0117) is the top: the exclusive variants, never from an egg.
StationConfig.RARITY_FLOOR = {
	common = 0,
	uncommon = 180,
	rare = 260,
	epic = 400,
	legendary = 550,
	mythic = 800,
	divine = 1100,
	celestial = 1600,
	eternal = 2300, -- decision 0117
} :: { [string]: number }
StationConfig.TITAN_BAND = 1.6
StationConfig.TWIST_PER = 20

-- Roles (decision 0027): three team roles, each with its own job in a wave fight (BattleRules),
-- and the Titan, which fills the team's fourth slot.
StationConfig.ROLES = { "attack", "defense", "utility" }
StationConfig.TITAN = "titan"

-- Groups (decision 0029): a pack animal gains PACK_PCT % attack and HP for each other pack
-- animal on its team; a solitary animal gains SOLITARY_PCT % when no teammate shares its role.
StationConfig.GROUPS = { "pack", "solitary" }
StationConfig.PACK_PCT = 10
StationConfig.SOLITARY_PCT = 25

-- Variants (decision 0110, replacing the two tiers of decision 0037): each has its own `mult`, set so its
-- power lands in its rarity's band (StationRules.powerRarity; a spec checks). How often one hatches is set
-- egg by egg (EGGS, `rare`).
local function v(id: string, name: string, tier: string, twist: Stat, mult: number, exclusive: boolean?): Variant
	return { id = id, name = name, tier = tier, twist = twist, mult = mult, exclusive = exclusive }
end

-- speed, strength, stamina, mana, health, defence
local function s(speed: number, strength: number, stamina: number, mana: number, health: number, defence: number): Stats
	return {
		speed = speed,
		strength = strength,
		stamina = stamina,
		mana = mana,
		health = health,
		defence = defence,
	}
end

-- Small African beta pool: one common and one uncommon per role, a rare lion, and the Titan. Rarity by power
-- (decision 0110): the Tortoise is uncommon, the Rhino rare, the Titan Elephant epic.
-- Pack: jackal (dog), lion (cat), meerkat, flamingo (bird), giraffe, elephant. Solitary: tortoise, cheetah, rhino.
-- Two variants each (decisions 0037, 0110): each at least epic, its rarity by its power. Its model is the asset "creature_<species>_<first word of its id>".
StationConfig.SPECIES = {
	{
		id = "jackal",
		name = "Jackal",
		role = "attack",
		group = "pack",
		rarity = "common",
		stats = s(42, 22, 15, 18, 30, 10),
		variants = {
			v("pharaoh_jackal", "Pharaoh Jackal", "mythic", "mana", 5.75),
			v("sphinx_jackal", "Sphinx Jackal", "legendary", "speed", 4),
			v("odin_jackal", "Odin Jackal", "divine", "strength", 8.1), -- decision 0136
			v("zeus_jackal", "Zeus Jackal", "legendary", "speed", 4.05), -- decision 0136
			v("dino_jackal", "Raptor Jackal", "legendary", "speed", 4.2), -- the Dino Egg's (decision 0190)
			v("ocean_jackal", "Shark Jackal", "legendary", "speed", 4.2), -- the Ocean Egg's (decision 0201)
		},
	},
	{
		id = "tortoise",
		name = "Tortoise",
		role = "defense",
		group = "solitary",
		rarity = "uncommon",
		stats = s(5, 25, 48, 20, 55, 50),
		variants = {
			v("gemshell_tortoise", "Gemshell Tortoise", "epic", "defence", 2),
			v("island_tortoise", "Island Tortoise", "mythic", "health", 4.05),
			v("woodland_tortoise", "Woodland Tortoise", "legendary", "stamina", 2.85), -- decision 0136
			v("mesa_tortoise", "Mesa Tortoise", "epic", "strength", 2), -- decision 0136
			v("dino_tortoise", "Stego Tortoise", "legendary", "defence", 3), -- the Dino Egg's (decision 0191)
			v("sahara_tortoise", "Sunfire War-Tortoise", "eternal", "defence", 11, true), -- decision 0117
		},
	},
	{
		id = "meerkat",
		name = "Meerkat",
		role = "utility",
		group = "pack",
		rarity = "common",
		stats = s(30, 8, 15, 42, 25, 8),
		variants = {
			-- the ids stay so saves and eggs keep them; SHANNON renamed them to fit their models (decision 0102)
			v("storm_meerkat", "Alien Meerkat", "epic", "mana", 2.9),
			v("star_meerkat", "Comet Meerkat", "legendary", "speed", 4),
			v("blackhole_meerkat", "Black Hole Meerkat", "mythic", "mana", 6.1), -- decision 0136
			v("dino_meerkat", "Frill Meerkat", "legendary", "speed", 4.3), -- the Dino Egg's (decision 0192)
		},
	},
	{
		id = "cheetah",
		name = "Cheetah",
		role = "attack",
		group = "solitary",
		rarity = "uncommon",
		stats = s(70, 35, 20, 20, 45, 15),
		variants = {
			v("lightning_cheetah", "Lightning Cheetah", "epic", "speed", 2),
			-- the id stays "fire_cheetah" so saves and eggs keep it; SHANNON made it the Thunder Cheetah (decision 0102)
			v("fire_cheetah", "Thunder Cheetah", "mythic", "strength", 4),
			v("hurricane_cheetah", "Hurricane Cheetah", "legendary", "stamina", 2.8), -- decision 0136
			v("dino_cheetah", "Carno Cheetah", "epic", "speed", 2.4), -- the Dino Egg's (decision 0193)
		},
	},
	{
		id = "rhino",
		name = "Rhino",
		role = "defense",
		group = "solitary",
		rarity = "rare",
		stats = s(25, 50, 60, 10, 70, 55),
		variants = {
			v("lava_rhino", "Lava Rhino", "legendary", "strength", 2),
			v("crystal_rhino", "Crystal Rhino", "divine", "defence", 4),
			v("earth_rhino", "Earth Rhino", "epic", "health", 1.55), -- decision 0136
			v("sahara_rhino", "Molten Sun Rhino", "eternal", "strength", 8, true), -- decision 0117
			v("dino_rhino", "Ankylo Rhino", "mythic", "defence", 3.2), -- the Dino Egg's (decision 0184)
			v("ocean_rhino", "Anglerfish Rhino", "legendary", "defence", 2.4), -- the Ocean Egg's (decision 0200)
		},
	},
	{
		id = "flamingo",
		name = "Flamingo",
		role = "utility",
		group = "pack",
		rarity = "common",
		stats = s(27, 9, 27, 58, 45, 13),
		variants = {
			v("phoenix_flamingo", "Phoenix Flamingo", "legendary", "mana", 3),
			v("peacock_flamingo", "King Flamingo", "epic", "stamina", 2.25), -- renamed by SHANNON (decision 0102); the id stays
			v("thunderbird_flamingo", "Thunderbird Flamingo", "legendary", "speed", 3.2), -- decision 0136
			v("frost_flamingo", "Frost Phoenix Flamingo", "legendary", "defence", 3.2), -- decision 0136
			v("dino_flamingo", "Ptero Flamingo", "epic", "mana", 2.5), -- the Dino Egg's (decision 0194)
		},
	},
	{
		id = "lion",
		name = "Lion",
		role = "attack",
		group = "pack",
		rarity = "rare",
		stats = s(55, 90, 40, 25, 70, 30),
		variants = {
			v("sun_lion", "Sun Lion", "divine", "strength", 3.85),
			v("shadow_lion", "Shadow Lion", "mythic", "speed", 2.6),
			v("moon_lion", "Moon Lion", "divine", "mana", 3.85), -- decision 0136
			v("sahara_lion", "Sahara Guardian", "eternal", "strength", 7, true), -- decision 0117
			v("dino_lion", "Dino Lion", "mythic", "strength", 3.2), -- the Dino Egg's (decision 0187)
			v("ocean_lion", "Lionfish Lion", "legendary", "strength", 2.4), -- the Ocean Egg's (decision 0197)
		},
	},
	{ -- decision 0079: draft numbers, a little over the Lion's total
		id = "giraffe",
		name = "Giraffe",
		role = "utility",
		group = "pack",
		rarity = "rare",
		stats = s(50, 60, 45, 55, 80, 25),
		variants = {
			v("diamond_giraffe", "Diamond Giraffe", "mythic", "defence", 2.7),
			v("acacia_giraffe", "Acacia Giraffe", "legendary", "health", 1.9), -- decision 0103
			v("amber_giraffe", "Amber Giraffe", "epic", "stamina", 1.35), -- decision 0136
			v("dino_giraffe", "Diplo Giraffe", "legendary", "health", 1.9), -- the Dino Egg's (decision 0195)
		},
	},
	{
		id = "elephant",
		name = "Elephant",
		role = "titan",
		group = "pack",
		rarity = "epic",
		stats = s(30, 160, 180, 60, 200, 120),
		variants = {
			v("frost_elephant", "Frost Mammoth", "divine", "health", 2.65),
			v("war_elephant", "War Elephant", "mythic", "strength", 2),
			v("dino_elephant", "Dino-Elephant", "celestial", "stamina", 3.8), -- decision 0136
			v("ocean_elephant", "Orca Elephant", "mythic", "strength", 2.2), -- the Ocean Egg's (decision 0196)
			v("sahara_elephant", "Sahara Mammoth", "eternal", "strength", 5, true), -- decision 0117
		},
	},
} :: { Species }

-- The Shadow Legion (decision 0104, replacing the Hexbound of decisions 0040 and 0041): SHANNON's ForgeGUI
-- enemies of the endless waves, each its own model. Knights, heavy knights and battle priests (they heal
-- the enemies) fight from the first wave, one of each role; something new turns up every wave or few after
-- that: archers at 3, shieldbearers at 4, the ogre enforcer at 5, the darkcaster (a damage mage) at 6, the
-- berserker at 7, crossbows at 9, cavalry at 11, the necromancer (raises a fallen enemy, once each) at 12, the ogre
-- commander at 15, the shieldbearer commander at 18, the siege golem at 22 and the cavalry commander at
-- 26. A dragon ends every 10th wave: the strongest one the wave allows (the dark drake from 10, the
-- shadow dragon from 30, the ancient alpha dragon from 60). Draft numbers: the ones that replace an old
-- enemy keep its stats, so the waves stay as hard. Their model is "foe_<kind>[_<word>]_forge".
StationConfig.FOE_KINDS = { "knight", "archer", "mage", "ogre", "golem", "cavalry", "dragon" }
StationConfig.FOES = {
	{
		id = "shadow_knight",
		about = "A Legion foot soldier, quick on its feet. Stronger with other pack foes beside it.",
		name = "Shadow Knight",
		kind = "knight",
		model = "foe_knight_forge",
		role = "attack",
		group = "pack",
		stats = s(38, 24, 16, 14, 32, 14),
		from = 1,
	},
	{
		id = "heavy_knight",
		about = "Slow, heavily armoured and hard to wear down. Your animals must cut through it first.",
		name = "Heavy Knight",
		kind = "knight",
		model = "foe_knight_heavy_forge",
		role = "defense",
		group = "solitary",
		stats = s(8, 26, 48, 12, 58, 58),
		from = 1,
	},
	{
		id = "shadow_archer",
		about = "Fast and frail. Its arrows sting, but it falls quickly once it is reached.",
		name = "Shadow Archer",
		kind = "archer",
		model = "foe_archer_forge",
		role = "attack",
		group = "pack",
		stats = s(46, 24, 14, 14, 26, 8),
		from = 3,
	},
	{
		id = "shieldbearer",
		about = "A wall of iron, the toughest armour of the early waves. Your team must break it first.",
		name = "Shieldbearer",
		kind = "knight",
		model = "foe_knight_shield_forge",
		role = "defense",
		group = "pack",
		stats = s(12, 16, 44, 10, 54, 66),
		from = 4,
	},
	{
		id = "ogre_enforcer",
		about = "Huge fists and huge health. Every blow lands like a falling tree.",
		name = "Ogre Enforcer",
		kind = "ogre",
		model = "foe_ogre_forge",
		size = 1.15,
		role = "attack",
		group = "solitary",
		stats = s(24, 80, 28, 8, 76, 22),
		from = 5,
	},
	{
		id = "darkcaster",
		about = "Hurls dark bolts that hit hard and fills its power fast. Thin-skinned: kill it first.",
		name = "Darkcaster",
		kind = "mage",
		model = "foe_mage_forge",
		role = "attack",
		group = "solitary",
		stats = s(26, 56, 14, 72, 38, 8),
		from = 6,
	},
	{
		id = "berserker",
		about = "Swings fast and hard with almost no armour. Win the trade quickly or lose it.",
		name = "Berserker",
		kind = "knight",
		model = "foe_knight_berserker_forge",
		size = 1.1,
		role = "attack",
		group = "solitary",
		stats = s(52, 60, 22, 20, 44, 10),
		from = 7,
	},
	{
		id = "battle_priest",
		about = "Heals its most hurt ally with every strike. Take it down before the rest.",
		name = "Battle Priest",
		kind = "mage",
		model = "foe_mage_priest_forge",
		role = "utility",
		group = "pack",
		stats = s(28, 8, 16, 44, 28, 10),
		from = 1,
	},
	{
		id = "crossbow_troop",
		about = "Slow to reload, but every bolt hits like a hammer.",
		name = "Crossbow Troop",
		kind = "archer",
		model = "foe_archer_crossbow_forge",
		role = "attack",
		group = "solitary",
		stats = s(16, 70, 26, 14, 50, 16),
		from = 9,
	},
	{
		id = "cavalry",
		about = "The fastest rider of the Legion, charging in again and again. Stronger in a pack.",
		name = "Cavalry",
		kind = "cavalry",
		model = "foe_cavalry_forge",
		size = 1.1,
		role = "attack",
		group = "pack",
		stats = s(72, 40, 30, 14, 48, 24),
		from = 11,
	},
	{
		id = "necromancer",
		about = "Its power raises its fallen allies back into the fight. Kill it first.",
		name = "Necromancer",
		kind = "mage",
		model = "foe_mage_necromancer_forge",
		size = 1.15,
		role = "attack",
		group = "solitary",
		stats = s(20, 30, 30, 70, 46, 20),
		ability = "revive",
		from = 12,
	},
	{
		id = "ogre_commander",
		about = "The strongest arms in the Legion, and stronger still with its pack around it.",
		name = "Ogre Commander",
		kind = "ogre",
		model = "foe_ogre_commander_forge",
		size = 1.3,
		role = "attack",
		group = "pack",
		stats = s(46, 92, 40, 20, 84, 28),
		from = 15,
	},
	{
		id = "shieldbearer_commander",
		about = "Armour almost nothing gets through. Your animals must break it before anything else.",
		name = "Shieldbearer Commander",
		kind = "knight",
		model = "foe_knight_shield_commander_forge",
		size = 1.3,
		role = "defense",
		group = "solitary",
		stats = s(14, 30, 56, 24, 80, 90),
		from = 18,
	},
	{
		id = "siege_golem",
		about = "A walking fortress: slow and nearly unbreakable. Its power strikes your whole team.",
		name = "Siege Golem",
		kind = "golem",
		model = "foe_golem_forge",
		size = 1.45,
		role = "defense",
		group = "solitary",
		stats = s(6, 60, 64, 10, 110, 96),
		ability = "sweep",
		from = 22,
	},
	{
		id = "cavalry_commander",
		about = "Fast, strong and well armoured: the finest rider of the Legion.",
		name = "Cavalry Commander",
		kind = "cavalry",
		model = "foe_cavalry_commander_forge",
		size = 1.3,
		role = "attack",
		group = "solitary",
		stats = s(82, 84, 44, 24, 90, 40),
		from = 26,
	},
	{
		id = "dark_drake",
		about = "The first boss. Its fire breath strikes your whole team at once: keep your health up.",
		name = "Dark Drake",
		kind = "dragon",
		model = "foe_dragon_drake_forge",
		size = 1.9,
		role = "attack",
		group = "solitary",
		stats = s(46, 70, 36, 46, 108, 38),
		ability = "sweep",
		boss = 10,
	},
	{
		id = "shadow_dragon",
		about = "A boss of the deep waves, with huge health and a breath that strikes your whole team.",
		name = "Shadow Dragon",
		kind = "dragon",
		model = "foe_dragon_forge",
		size = 2.0,
		role = "attack",
		group = "solitary",
		stats = s(70, 130, 70, 80, 200, 90),
		ability = "sweep",
		boss = 30,
	},
	{
		id = "ancient_alpha_dragon",
		about = "The oldest dragon of the Legion. Its breath strikes your whole team; only the best teams last.",
		name = "Ancient Alpha Dragon",
		kind = "dragon",
		model = "foe_dragon_alpha_forge",
		size = 1.8,
		role = "attack",
		group = "solitary",
		stats = s(100, 200, 100, 120, 320, 160),
		ability = "sweep",
		boss = 60,
	},
} :: { Foe }

-- Eggs (decisions 0056, 0110, 0137). A hatch first rolls the egg's rare drops: each variant it lists is a drop of
-- its own, `ppm` hatches in a million. If none hits, it rolls a basic animal by `odds`. Twelve eggs up the waves.
-- Which animals an egg holds and how often each rarity hatches are SHANNON's, set on the Workboard (decision 0137):
-- an egg holds a few neighbouring rarities, its lowest the likeliest, the animals of a rarity sharing its chance
-- evenly. The first seven hold basic animals too; the last five (`only`) nothing but variants. The Golden Egg is the
-- gamble: every animal at a small chance, open at wave 5 and dear. The Crown Egg is empty for later creatures and
-- cannot be bought. Every hatch from the Celestial and Crown Eggs has a coat, and the Crown Egg's Prismatic is far
-- likelier (decision 0110). The contents are generated: do not hand-tune a row, change the Workboard pick.
-- The dinosaur left these eggs for the Dino Egg (SECRET_EGGS, decision 0182): the Divine and Celestial Eggs hold the
-- same five, and every Celestial hatch has a coat.
-- Prices are for the campaign's 100 battles (QA sweep, ECO-3; decision 0168, batch 6): the egg a region's boss opens
-- costs 5 to 10 replays of that region (a cheaper egg of the same region less, the Golden Egg 10), where the old
-- prices, set for 300 waves, were 30 to 300. The spec holds the rule.
-- Eggs open by region (QA sweep, ECO-7, SRV-18; decision 0168, batch 8): the campaign's best battle stops at 100, so
-- the eggs that opened at waves 140 to 230 could never be met. The Wild Egg is open from the start, then a region's
-- boss opens Safari (1), Dusk (2), Oasis (3), Ivory (4), Legend (5), Mythic (6), Divine (8) and Celestial (10), each
-- priced again for its region. The Crown Egg stays out of reach: it holds nothing yet.
local function w(species: string, variant: string, ppm: number): Rare -- a variant's hatches in a million
	return { s = species, v = variant, ppm = ppm }
end
local function egg(e: any): Egg
	return e :: Egg
end

StationConfig.EGGS = {
	egg({
		id = "meadow",
		name = "Meadow Egg",
		price = 100,
		xp = 10,
		hatch = 60,
		odds = {
			{ id = "flamingo", bp = 3334 },
			{ id = "jackal", bp = 3333 },
			{ id = "meerkat", bp = 3333 },
		},
		rare = {},
	}),
	egg({
		id = "wild",
		name = "Wild Egg",
		price = 500, -- (was 1,500)
		xp = 40,
		hatch = 600, -- (no `wave`: open from the start again, so it is the first egg to want; ECO-7)
		odds = {
			{ id = "flamingo", bp = 2222 },
			{ id = "jackal", bp = 2222 },
			{ id = "meerkat", bp = 2222 },
			{ id = "cheetah", bp = 1667 },
			{ id = "tortoise", bp = 1667 },
		},
		rare = {},
		coat = "storm",
	}),
	egg({
		id = "safari",
		name = "Safari Egg",
		price = 1_500, -- (was 6,000; decision 0121: was 15,000)
		xp = 150,
		hatch = 3600,
		wave = 10,
		odds = {
			{ id = "cheetah", bp = 3704 },
			{ id = "tortoise", bp = 3704 },
			{ id = "giraffe", bp = 852 },
			{ id = "lion", bp = 852 },
			{ id = "rhino", bp = 852 },
			{ id = "elephant", bp = 36 },
		},
		rare = {
			w("giraffe", "amber_giraffe", 3571),
			w("rhino", "earth_rhino", 3571),
			w("cheetah", "lightning_cheetah", 3571),
			w("tortoise", "mesa_tortoise", 3571),
			w("flamingo", "peacock_flamingo", 3571),
			w("meerkat", "storm_meerkat", 3571),
		},
		coat = "ember",
	}),
	egg({
		id = "golden",
		name = "Golden Egg",
		gamble = true,
		price = 2_000, -- (was 60,000: ten Safari Eggs for a hatch worse than one. QA sweep, ECO-21)
		xp = 500,
		hatch = 14400,
		wave = 5,
		odds = {
			{ id = "flamingo", bp = 1647 },
			{ id = "jackal", bp = 1645 },
			{ id = "meerkat", bp = 1645 },
			{ id = "cheetah", bp = 1683 },
			{ id = "tortoise", bp = 1683 },
			{ id = "giraffe", bp = 561 },
			{ id = "lion", bp = 561 },
			{ id = "rhino", bp = 561 },
			{ id = "elephant", bp = 14 },
		},
		rare = {
			w("giraffe", "amber_giraffe", 1428),
			w("rhino", "earth_rhino", 1428),
			w("cheetah", "lightning_cheetah", 1428),
			w("tortoise", "mesa_tortoise", 1428),
			w("flamingo", "peacock_flamingo", 1428),
			w("meerkat", "storm_meerkat", 1428),
			w("giraffe", "acacia_giraffe", 111),
			w("flamingo", "frost_flamingo", 111),
			w("cheetah", "hurricane_cheetah", 111),
			w("rhino", "lava_rhino", 111),
			w("flamingo", "phoenix_flamingo", 111),
			w("meerkat", "star_meerkat", 111),
			w("flamingo", "thunderbird_flamingo", 111),
			w("tortoise", "woodland_tortoise", 111),
			w("jackal", "zeus_jackal", 111),
			w("meerkat", "blackhole_meerkat", 19),
			w("giraffe", "diamond_giraffe", 19),
			w("cheetah", "fire_cheetah", 19),
			w("tortoise", "island_tortoise", 19),
			w("jackal", "pharaoh_jackal", 19),
			w("lion", "shadow_lion", 19),
			w("elephant", "war_elephant", 19),
			w("rhino", "crystal_rhino", 26),
			w("elephant", "frost_elephant", 26),
			w("lion", "moon_lion", 26),
			w("jackal", "odin_jackal", 26),
			w("lion", "sun_lion", 26),
		},
		coat = "gilded",
	}),
	egg({
		id = "dusk",
		name = "Dusk Egg",
		price = 3_000, -- (was 30,000)
		xp = 800,
		hatch = 6 * 3600,
		wave = 20,
		odds = {
			{ id = "giraffe", bp = 3219 },
			{ id = "lion", bp = 3218 },
			{ id = "rhino", bp = 3218 },
			{ id = "elephant", bp = 345 },
		},
		rare = {
			w("giraffe", "amber_giraffe", 28571),
			w("rhino", "earth_rhino", 28571),
			w("cheetah", "lightning_cheetah", 28571),
			w("tortoise", "mesa_tortoise", 28571),
			w("flamingo", "peacock_flamingo", 28571),
			w("meerkat", "storm_meerkat", 28571),
		},
		coat = "obsidian",
	}),
	egg({
		id = "oasis",
		name = "Oasis Egg",
		price = 5_000, -- (was 10,000 for region 4; 150,000 before)
		xp = 1200,
		hatch = 8 * 3600,
		wave = 30, -- (was 40)
		odds = {
			{ id = "giraffe", bp = 2829 },
			{ id = "lion", bp = 2828 },
			{ id = "rhino", bp = 2828 },
			{ id = "elephant", bp = 1515 },
		},
		rare = {
			w("giraffe", "amber_giraffe", 71428),
			w("rhino", "earth_rhino", 71428),
			w("cheetah", "lightning_cheetah", 71428),
			w("tortoise", "mesa_tortoise", 71428),
			w("flamingo", "peacock_flamingo", 71428),
			w("meerkat", "storm_meerkat", 71428),
			w("giraffe", "acacia_giraffe", 11111),
			w("flamingo", "frost_flamingo", 11111),
			w("cheetah", "hurricane_cheetah", 11111),
			w("rhino", "lava_rhino", 11111),
			w("flamingo", "phoenix_flamingo", 11111),
			w("meerkat", "star_meerkat", 11111),
			w("flamingo", "thunderbird_flamingo", 11111),
			w("tortoise", "woodland_tortoise", 11111),
			w("jackal", "zeus_jackal", 11111),
		},
		coat = "verdant",
	}),
	egg({
		id = "ivory",
		name = "Ivory Egg",
		price = 9_000, -- (was 80,000 for region 8; 750,000 before)
		xp = 2000,
		hatch = 12 * 3600,
		wave = 40, -- (was 80)
		odds = {
			{ id = "elephant", bp = 10000 },
		},
		rare = {
			w("giraffe", "amber_giraffe", 114285),
			w("rhino", "earth_rhino", 114285),
			w("cheetah", "lightning_cheetah", 114285),
			w("tortoise", "mesa_tortoise", 114285),
			w("flamingo", "peacock_flamingo", 114285),
			w("meerkat", "storm_meerkat", 114285),
			w("giraffe", "acacia_giraffe", 22222),
			w("flamingo", "frost_flamingo", 22222),
			w("cheetah", "hurricane_cheetah", 22222),
			w("rhino", "lava_rhino", 22222),
			w("flamingo", "phoenix_flamingo", 22222),
			w("meerkat", "star_meerkat", 22222),
			w("flamingo", "thunderbird_flamingo", 22222),
			w("tortoise", "woodland_tortoise", 22222),
			w("jackal", "zeus_jackal", 22222),
		},
		coat = "frost",
	}),
	egg({
		id = "legend",
		name = "Legend Egg",
		price = 15_000, -- (was 250,000 for region 10; 2,750,000 before)
		xp = 3000,
		hatch = 16 * 3600,
		wave = 50, -- (was 100)
		only = true,
		odds = {},
		rare = {
			w("giraffe", "acacia_giraffe", 88899),
			w("flamingo", "frost_flamingo", 88888),
			w("cheetah", "hurricane_cheetah", 88888),
			w("rhino", "lava_rhino", 88888),
			w("flamingo", "phoenix_flamingo", 88888),
			w("meerkat", "star_meerkat", 88888),
			w("flamingo", "thunderbird_flamingo", 88888),
			w("tortoise", "woodland_tortoise", 88888),
			w("jackal", "zeus_jackal", 88888),
			w("meerkat", "blackhole_meerkat", 28571),
			w("giraffe", "diamond_giraffe", 28571),
			w("cheetah", "fire_cheetah", 28571),
			w("tortoise", "island_tortoise", 28571),
			w("jackal", "pharaoh_jackal", 28571),
			w("lion", "shadow_lion", 28571),
			w("elephant", "war_elephant", 28571),
		},
		coat = "spectral",
	}),
	egg({
		id = "mythic",
		name = "Mythic Egg",
		price = 25_000, -- (was 25,000,000 at wave 140, which the campaign never reaches)
		xp = 5000,
		hatch = 24 * 3600,
		wave = 60,
		only = true,
		odds = {},
		rare = {
			w("meerkat", "blackhole_meerkat", 114290),
			w("giraffe", "diamond_giraffe", 114285),
			w("cheetah", "fire_cheetah", 114285),
			w("tortoise", "island_tortoise", 114285),
			w("jackal", "pharaoh_jackal", 114285),
			w("lion", "shadow_lion", 114285),
			w("elephant", "war_elephant", 114285),
			w("rhino", "crystal_rhino", 40000),
			w("elephant", "frost_elephant", 40000),
			w("lion", "moon_lion", 40000),
			w("jackal", "odin_jackal", 40000),
			w("lion", "sun_lion", 40000),
		},
		coat = "galaxy",
	}),
	egg({
		id = "divine",
		name = "Divine Egg",
		price = 75_000, -- (was 200,000,000 at wave 180)
		xp = 8000,
		hatch = 36 * 3600,
		wave = 80,
		only = true,
		odds = {},
		rare = {
			w("rhino", "crystal_rhino", 200000),
			w("elephant", "frost_elephant", 200000),
			w("lion", "moon_lion", 200000),
			w("jackal", "odin_jackal", 200000),
			w("lion", "sun_lion", 200000),
		},
		coat = "prismatic",
	}),
	egg({
		id = "celestial",
		name = "Celestial Egg",
		price = 220_000, -- (was 3,000,000,000 at wave 230)
		xp = 12000,
		hatch = 48 * 3600,
		wave = 100,
		only = true,
		odds = {},
		rare = {
			w("rhino", "crystal_rhino", 200000),
			w("elephant", "frost_elephant", 200000),
			w("lion", "moon_lion", 200000),
			w("jackal", "odin_jackal", 200000),
			w("lion", "sun_lion", 200000),
		},
		always = true,
	}),
	egg({
		id = "crown",
		name = "Crown Egg",
		price = 125_000_000_000,
		xp = 20000,
		hatch = 72 * 3600,
		wave = 260,
		only = true,
		odds = {},
		rare = {}, -- empty on purpose, for later creatures (decision 0137): it cannot be bought
		coat = "prismatic",
		times = 20,
		always = true,
	}),
} :: { Egg }

-- Secret eggs (decision 0182): not in EGGS, so no shop, podium or egg list shows them and nobody can buy one; only
-- the game hands one out. The Dino Egg comes from the Fossil Dig (DigRules.egg) and is the only way to a dinosaur.
-- A new dinosaur: its variant on its species (SPECIES, `tier` the rarity its power earns), its trait
-- (RumbleRules), a row here (the ppm add up to a million), its model and rainbow coat. The Dino-Elephant is meant
-- to stay the egg's best drop (SHANNON): give it the smallest share once there are others.
StationConfig.DINO_EGG = "dino"
StationConfig.OCEAN_EGG = "ocean"
StationConfig.SECRET_EGGS = {
	egg({
		id = StationConfig.DINO_EGG,
		name = "Dino Egg",
		price = 0,
		xp = 0,
		hatch = 8 * 3600, -- (three a day can be found: one nest keeps up)
		secret = true,
		only = true,
		odds = {},
		rare = {
			w("cheetah", "dino_cheetah", 140000),
			w("flamingo", "dino_flamingo", 140000),
			w("giraffe", "dino_giraffe", 120000),
			w("jackal", "dino_jackal", 120000),
			w("tortoise", "dino_tortoise", 120000),
			w("meerkat", "dino_meerkat", 120000),
			w("rhino", "dino_rhino", 90000),
			w("lion", "dino_lion", 90000),
			w("elephant", "dino_elephant", 60000), -- the egg's best drop
		},
	}),
	-- The Ocean Egg (decision 0196): the Fishing Hole's rare catch (FishingRules.CATCHES) and the only way to an ocean
	-- animal. A new one: its variant on its species, a row here (the ppm add up to a million), its model and coats.
	egg({
		id = StationConfig.OCEAN_EGG,
		name = "Ocean Egg",
		price = 0,
		xp = 0,
		hatch = 6 * 3600,
		secret = true,
		only = true,
		odds = {},
		rare = {
			w("jackal", "ocean_jackal", 300000),
			w("lion", "ocean_lion", 275000),
			w("rhino", "ocean_rhino", 275000),
			w("elephant", "ocean_elephant", 150000), -- the egg's best drop
		},
	}),
} :: { Egg }

-- Out of the game (SHANNON, 2026-12-03: "they are not in the game anymore but keep them in the professors team"):
-- no egg drops them; the Professor's team (StationIntro.TEAM) still has them, and anyone who hatched one keeps it.
StationConfig.RETIRED = { ["jackal/sphinx_jackal"] = true, ["tortoise/gemshell_tortoise"] = true }

-- The intro's three starter eggs (decision 0154; SHANNON, 2026-12-03: "keep them as meadow eggs but make them drop
-- like a gold egg with every creature and make them kinda generous like every 100 or so players gets a legendary
-- and give everyone a rare or epic at least"). Held as Meadow Eggs; what hatches is rolled from this, never sold
-- (so not in EGGS): every animal and every egg variant but the RETIRED ones. About a quarter of hatches are rare or
-- better, and with StationIntro's guarantee about one player in a hundred gets a legendary or rarer (the StationIntro
-- spec).
StationConfig.STARTER_EGG = egg({
	id = "starter",
	name = "Meadow Egg",
	price = 0,
	xp = 0,
	hatch = 60,
	odds = {
		{ id = "flamingo", bp = 1800 },
		{ id = "jackal", bp = 1800 },
		{ id = "meerkat", bp = 1800 },
		{ id = "cheetah", bp = 1235 },
		{ id = "tortoise", bp = 1235 },
		{ id = "giraffe", bp = 700 },
		{ id = "lion", bp = 700 },
		{ id = "rhino", bp = 700 },
		{ id = "elephant", bp = 30 },
	},
	rare = {
		w("giraffe", "amber_giraffe", 3000), -- epic
		w("rhino", "earth_rhino", 3000),
		w("cheetah", "lightning_cheetah", 3000),
		w("tortoise", "mesa_tortoise", 3000),
		w("flamingo", "peacock_flamingo", 3000),
		w("meerkat", "storm_meerkat", 3000),
		w("giraffe", "acacia_giraffe", 150), -- legendary
		w("flamingo", "frost_flamingo", 150),
		w("cheetah", "hurricane_cheetah", 150),
		w("rhino", "lava_rhino", 150),
		w("flamingo", "phoenix_flamingo", 150),
		w("meerkat", "star_meerkat", 150),
		w("flamingo", "thunderbird_flamingo", 150),
		w("tortoise", "woodland_tortoise", 150),
		w("jackal", "zeus_jackal", 150),
		w("meerkat", "blackhole_meerkat", 50), -- mythic
		w("giraffe", "diamond_giraffe", 50),
		w("cheetah", "fire_cheetah", 50),
		w("tortoise", "island_tortoise", 50),
		w("jackal", "pharaoh_jackal", 50),
		w("lion", "shadow_lion", 50),
		w("elephant", "war_elephant", 50),
		w("rhino", "crystal_rhino", 40), -- divine
		w("elephant", "frost_elephant", 40),
		w("lion", "moon_lion", 40),
		w("jackal", "odin_jackal", 40),
		w("lion", "sun_lion", 40),
	},
})

-- Training stations (decision 0023): an animal left on a station slowly levels that station's stat.
StationConfig.STATIONS = {
	{ id = "track", name = "Speed Track", stat = "speed" },
	{ id = "gym", name = "Strength Gym", stat = "strength" },
	{ id = "pool", name = "Swim Pool", stat = "stamina" },
	{ id = "library", name = "Magic Library", stat = "mana" },
	{ id = "spring", name = "Healing Spring", stat = "health" },
	{ id = "guard", name = "Guard Yard", stat = "defence" },
} :: { Station }

-- Ranch upgrades (decision 0034): the ranch is a tycoon. Each upgrade is bought one level at a
-- time with coins and, higher up, samples (dropped by harder waves; not earnable until waves are
-- built). `base` is what a new ranch has, `value` what that level gives. Every level also changes
-- how the ranch looks (src/stations/Ranch.luau). Draft numbers: meant to be slow to afford.
-- Levels 3 to 5 are priced for the campaign's 100 battles (QA sweep, ECO-3; decision 0168, batch 6): level k is set
-- against a replay of region 2k - 1 (the Brooder's line 5 to 10 replays, no building over three times the Brooder),
-- about 0.6, a third and a quarter of the old prices. Levels 1 and 2 and the samples are as they were. The
-- Windmill is left whole: its price buys coins an hour, and it pays itself back in 33 to 333 hours as it is.
export type UpgradeLevel = { coins: number, samples: number, value: number }
export type Upgrade = {
	id: string,
	name: string,
	gives: string,
	base: number,
	levels: { UpgradeLevel },
	share: { number }?,
}
StationConfig.UPGRADES = {
	{
		id = "house",
		name = "Ranch House",
		gives = "animals training at once",
		base = 2,
		levels = {
			{ coins = 1000, samples = 0, value = 3 },
			{ coins = 8000, samples = 0, value = 4 },
			{ coins = 36000, samples = 15, value = 5 },
			{ coins = 100000, samples = 60, value = 6 },
		},
	},
	{
		id = "barn",
		name = "Barn",
		gives = "animals you can keep",
		base = 10,
		levels = {
			{ coins = 500, samples = 0, value = 20 },
			{ coins = 3000, samples = 0, value = 30 },
			{ coins = 9000, samples = 10, value = 45 },
			{ coins = 25000, samples = 40, value = 60 },
			{ coins = 100000, samples = 150, value = 80 },
		},
	},
	{
		id = "grounds",
		name = "Training Grounds",
		gives = "% training speed",
		base = 100,
		levels = {
			{ coins = 750, samples = 0, value = 115 },
			{ coins = 4000, samples = 0, value = 130 },
			{ coins = 12000, samples = 10, value = 150 },
			{ coins = 35000, samples = 40, value = 175 },
			{ coins = 125000, samples = 150, value = 200 },
		},
	},
	-- the homestead's other buildings (decision 0072): draft numbers, none playtested
	{
		id = "hatchery",
		name = "Hatchery",
		gives = "eggs hatching at once",
		base = 3,
		levels = {
			{ coins = 400, samples = 0, value = 4 },
			{ coins = 2500, samples = 0, value = 5 },
			{ coins = 7000, samples = 10, value = 6 },
			{ coins = 20000, samples = 40, value = 8 },
			{ coins = 75000, samples = 120, value = 10 },
		},
	},
	{
		id = "cellar",
		name = "Egg Storage", -- the cellar and its greenhouse (decision 0091)
		gives = "eggs you can store",
		base = 8,
		levels = {
			{ coins = 300, samples = 0, value = 12 },
			{ coins = 1500, samples = 0, value = 18 },
			{ coins = 5000, samples = 5, value = 24 },
			{ coins = 14000, samples = 30, value = 36 },
			{ coins = 50000, samples = 100, value = 48 },
		},
	},
	{
		id = "brooder",
		name = "Brooder",
		gives = "% hatching speed",
		base = 100,
		levels = {
			{ coins = 1000, samples = 0, value = 115 },
			{ coins = 5000, samples = 0, value = 130 },
			{ coins = 15000, samples = 10, value = 150 },
			{ coins = 40000, samples = 50, value = 175 },
			{ coins = 125000, samples = 150, value = 200 },
		},
	},
	{
		id = "windmill",
		name = "Windmill",
		gives = "coins an hour, also while you are away",
		-- decision 0124: or, when more, this share of the next wave's first clear an hour (percent, by level)
		share = { 2, 4, 6, 8, 10 },
		base = 0,
		levels = {
			{ coins = 2000, samples = 0, value = 60 },
			{ coins = 10000, samples = 0, value = 150 },
			{ coins = 40000, samples = 15, value = 400 },
			{ coins = 150000, samples = 50, value = 1000 },
			{ coins = 500000, samples = 150, value = 2500 },
		},
	},
	{
		id = "lodge",
		name = "Trophy Lodge",
		gives = "% coins from battles",
		base = 100,
		levels = {
			{ coins = 1500, samples = 0, value = 110 },
			{ coins = 8000, samples = 0, value = 120 },
			{ coins = 24000, samples = 15, value = 130 },
			{ coins = 60000, samples = 60, value = 140 },
			{ coins = 150000, samples = 200, value = 150 },
		},
	},
	{
		id = "den",
		name = "Titan's Den",
		gives = "% of the Titan's stats in battles",
		base = 100,
		levels = {
			{ coins = 3000, samples = 0, value = 104 },
			{ coins = 15000, samples = 5, value = 108 },
			{ coins = 36000, samples = 25, value = 112 },
			{ coins = 80000, samples = 80, value = 116 },
			{ coins = 200000, samples = 250, value = 120 },
		},
	},
	-- the War Camp (decision 0145): the player's own animals in every wave fight, at the Brooder's prices
	{
		id = "armory",
		name = "Armory",
		gives = "% your team's attack in battles",
		base = 100,
		levels = {
			{ coins = 1000, samples = 0, value = 105 },
			{ coins = 5000, samples = 0, value = 110 },
			{ coins = 15000, samples = 10, value = 116 },
			{ coins = 40000, samples = 50, value = 123 },
			{ coins = 125000, samples = 150, value = 130 },
		},
	},
	{
		id = "banners",
		name = "War Banners",
		gives = "% your team's health in battles",
		base = 100,
		levels = {
			{ coins = 1000, samples = 0, value = 105 },
			{ coins = 5000, samples = 0, value = 110 },
			{ coins = 15000, samples = 10, value = 116 },
			{ coins = 40000, samples = 50, value = 123 },
			{ coins = 125000, samples = 150, value = 130 },
		},
	},
	{
		id = "drums",
		name = "War Drums",
		-- (the HUD prints RumbleRules.headStart of the value under these words: QA sweep, ECO-11)
		gives = "% RUMBLE! charge at a region's start",
		base = 100,
		levels = {
			{ coins = 1000, samples = 0, value = 110 },
			{ coins = 5000, samples = 0, value = 120 },
			{ coins = 15000, samples = 10, value = 130 },
			{ coins = 40000, samples = 50, value = 140 },
			{ coins = 125000, samples = 150, value = 150 },
		},
	},
	-- the Fishing Hole on the pond's bank (decision 0159, FishingRules): every 30 power is one more bait in the bucket
	{
		id = "fishing",
		name = "Fishing Hole",
		gives = "% fishing power",
		base = 100,
		levels = {
			{ coins = 600, samples = 0, value = 130 },
			{ coins = 3500, samples = 0, value = 160 },
			{ coins = 11000, samples = 10, value = 190 },
			{ coins = 30000, samples = 40, value = 220 },
			{ coins = 110000, samples = 150, value = 250 },
		},
	},
} :: { Upgrade }

local function find<T>(list: { T }, id: string): T?
	for _, x in list do
		if (x :: any).id == id then
			return x
		end
	end
	return nil
end

function StationConfig.species(id: string): Species?
	return find(StationConfig.SPECIES, id)
end

-- The foe `id`, or nil. A foe is never a species: nothing that hatches or saves looks here.
function StationConfig.foe(id: string): Foe?
	return find(StationConfig.FOES, id)
end

-- Robux and the beta (decision 0117) --------------------------------------------------------------------------

-- Each exclusive variant is sold for Robux as a developer product. `product` is its Roblox developer product id:
-- nil until SHANNON creates the product on the Creator Dashboard. No shelf shows them (decision 0181): selling one
-- needs a shelf again. A receipt for a product is still granted. `beta` marks the beta reward's own.
export type Product = { id: string, s: string, v: string, product: number?, beta: boolean? }
StationConfig.PRODUCTS = {
	{ id = "sahara_lion", s = "lion", v = "sahara_lion", product = nil, beta = true },
	{ id = "sahara_elephant", s = "elephant", v = "sahara_elephant", product = nil },
	{ id = "sahara_tortoise", s = "tortoise", v = "sahara_tortoise", product = nil },
	{ id = "sahara_rhino", s = "rhino", v = "sahara_rhino", product = nil },
} :: { Product }
-- Ranch animals earn while away (decision 0124): every animal not on the team, not the Titan in its slot and
-- not training earns, each hour, its rarity's per-mille of the next wave's first clear, or its floor in coins when
-- that is more. Held HERD_HOURS hours; collected at the Ranch House.
StationConfig.HERD_PERMILLE = {
	common = 0.5,
	uncommon = 1,
	rare = 2,
	epic = 4,
	legendary = 8,
	mythic = 15,
	divine = 25,
	celestial = 40,
	secret = 50,
	eternal = 60,
} :: { [string]: number }
StationConfig.HERD_FLOOR = {
	common = 1,
	uncommon = 2,
	rare = 4,
	epic = 8,
	legendary = 15,
	mythic = 30,
	divine = 50,
	celestial = 80,
	secret = 100,
	eternal = 120,
} :: { [string]: number }

-- A fresh start for every save (decision 0160; SHANNON, 2026-12-04: "wipe all existing playdata saves for a fresh
-- playtest experience"). The game's stores (profiles, the trade ledger, the best-wave board) are named through
-- `store`, which adds this set's number from set 2 on. Raising it starts every player from nothing; the old stores
-- are kept as they were, so setting it back brings them back. Studio's `_studio` stores follow it too.
StationConfig.SAVE_SET = 2

-- The public game's universe (decision 0181): there the stores carry no suffix (`Saves.suffix`), so public players
-- start fresh and test progress stays behind in the `_staging` stores. Never change it: a change is a wipe.
StationConfig.PRODUCTION_UNIVERSE = 10778849796

function StationConfig.store(name: string): string
	return if StationConfig.SAVE_SET <= 1 then name else name .. StationConfig.SAVE_SET
end

-- Badges (decision 0178): each badge's id from the Creator Dashboard. 0 = not created yet, skipped without a word.
StationConfig.BADGES = {
	hatch = 0, -- first hatch
	titan = 0, -- first Titan
	region1 = 0, -- the region's boss beaten
	region2 = 0,
	region3 = 0,
	region4 = 0,
	region5 = 0,
	region6 = 0,
	region7 = 0,
	region8 = 0,
	region9 = 0,
	region10 = 0,
} :: { [string]: number }

-- The beta reward (decision 0155): while this is set, a save that claims every gift of a month's planner gets this
-- animal once (`Profile.beta`). That is the only way to it (decision 0181). Set it to nil when the beta ends.
StationConfig.BETA_GIFT = { s = "lion", v = "sahara_lion" } :: { s: string, v: string }?

-- Rumble Turns, the turn-based campaign and its intro, for everyone (opened on the owner's word, 13 December 2026;
-- decision 0168, "Opened to everyone"). false gives everyone but the admin the old real-time waves again.
-- shortcut: the judged presses and the battle's screens have not been seen at phone size, do that before publishing.
StationConfig.RUMBLE_OPEN = true

-- The Wheel Duel campaign (decision 0199), `wheel_campaign`, the bounty and the tower (`wheel_bounty`, `wheel_tower`) and the
-- requests of its rounds (`wheel_next`, `wheel_input`, `wheel_beat`): false keeps them to the admin. True since P15c, the flip
-- (the War Map's launch and cards, the intro's lesson, the old cards worn: P12d, P13, P15a, P15b). The card combat's
-- campaign, bounty and tower start no more while it is true (`campaignStart`); the admin's stage preview and lesson test stay
-- the admin's. false gives everyone the card combat again, until P16 deletes it.
StationConfig.WHEEL_OPEN = true

-- The product sold as Roblox developer product `productId`, or nil.
function StationConfig.product(productId: number): Product?
	for _, item in StationConfig.PRODUCTS do
		if item.product ~= nil and item.product == productId then
			return item
		end
	end
	return nil
end

-- The variant `variantId` of `speciesId`, or nil when either is unknown or they don't match.
function StationConfig.variant(speciesId: string, variantId: string): Variant?
	local species = StationConfig.species(speciesId)
	return if species then find(species.variants, variantId) else nil
end

function StationConfig.coat(id: string): Coat?
	return find(StationConfig.COATS, id)
end

-- The Fossil Dig (decision 0180) is under construction (SHANNON): until this is true its camp stands behind a sign
-- and only the owner may dig.
StationConfig.DIG_OPEN = false

function StationConfig.egg(id: string): Egg?
	return find(StationConfig.EGGS, id) or find(StationConfig.SECRET_EGGS, id)
end

-- Whether a secret egg holds this variant.
function StationConfig.secret(species: string, variant: string?): boolean
	for _, e in StationConfig.SECRET_EGGS do
		for _, row in e.rare do
			if row.s == species and row.v == variant then
				return true
			end
		end
	end
	return false
end

function StationConfig.station(id: string): Station?
	return find(StationConfig.STATIONS, id)
end

function StationConfig.upgrade(id: string): Upgrade?
	return find(StationConfig.UPGRADES, id)
end

return StationConfig
