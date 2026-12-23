--!strict
-- Pure Animal Stations saved profile (decisions 0025, 0027, 0029, 0034, 0036): defaults, sanitize,
-- the player level, buying eggs into the egg storage, hatching and opening them, the team
-- and its Titan slot, training (settled from timestamps in real time, also while the player is
-- away) and the ranch upgrades. Every change takes its inputs (the hatched animal, `now`)
-- as arguments, so SaveStore can run it twice. No Roblox APIs; the server owns the Rng and the clock.

local LevelRules = require("./LevelRules")
local RumbleData = require("./RumbleData")
local StationConfig = require("./StationConfig")
local StationRules = require("./StationRules")

local StationProgress = {}

type Stats = StationConfig.Stats
-- One owned animal: the hatched Owned fields plus an id, and where it trains (at = station id)
-- since when (os.time). coat: the coat it wears (decision 0110); rainbow = true beside coat = "rainbow"
-- (decision 0058: saves from before coats have only that).
export type Animal = {
	id: number,
	s: string,
	v: string?,
	stats: Stats,
	trained: Stats?,
	rainbow: boolean?,
	coat: string?,
	at: string?,
	since: number?,
	slot: number?, -- training: the team slot it left (0 = the Titan's), where Stop puts it back
	locked: boolean?, -- its owner locked it: it cannot go in a trade (decision 0099)
}
-- A finished trade as the save remembers it (decision 0099): its id (the ledger's), who with, the names
-- of what went each way and when. `trades.log` keeps the newest TRADE_LOG; a trade whose id is in it
-- has been applied to this save, which is what makes the ledger's heal safe to run again.
export type TradeEntry = { id: string, with: string, gave: { string }, got: { string }, at: number }
export type Trades = { day: number, count: number, total: number, off: boolean, log: { TradeEntry } }
-- A bought egg: which egg, since when it has been hatching (os.time; nil while it waits in the
-- egg storage), and the animal the server rolled for it when it was bought. The animal is never
-- sent to the client (`public`).
-- `quick`: one of the intro's starter eggs, which hatches in QUICK_SECONDS (decision 0116).
-- `warm`: the share of its hatch time Turn the Egg has taken off (0 to BROOD_CAP), `tended`: when it was last turned
-- (os.time), for the wait between runs (decision 0202).
export type HeldEgg = {
	egg: string,
	since: number?,
	animal: StationRules.Owned,
	quick: boolean?,
	warm: number?,
	tended: number?,
}
-- A boost (decision 0094): from `from` to `to` (os.time), eggs hatch (or animals train) twice as fast.
export type Window = { from: number, to: number }
export type Boosts = { hatch: { Window }, train: { Window } }
-- The planners and the daily wheel (decision 0094, StationRewards): `day` the last UTC day counted (days
-- since 1970), the week and month being counted (the Monday's day; year * 12 + month - 1), days logged and
-- rewards claimed in each, the last free spin's day, extra spins, spins since a jackpot, and eggs won
-- while the egg storage was full, waiting for room.
export type Rewards = {
	day: number,
	week: number,
	weekDays: number,
	weekGot: number,
	month: number,
	monthDays: number,
	monthGot: { number },
	spinDay: number,
	spins: number,
	pity: number,
	pending: { HeldEgg },
}
-- A campaign run of Rumble Turns left without backing out (decision 0167 H): the level it was on as that level
-- began (RumbleRules.snapshot) and when it was kept (os.time).
export type Run = RumbleData.Snapshot & { at: number }
export type Profile = {
	version: number,
	coins: number,
	nextId: number,
	animals: { Animal },
	team: { number }, -- animal ids, at most TEAM_SIZE, never a Titan or one that is training
	titan: number?, -- the fourth slot: one Titan's id (decision 0027)
	best: number, -- highest wave cleared (LevelRules.LAST at most)
	xp: number, -- player XP; the player level comes from it (playerLevel)
	samples: number, -- dropped by harder waves; with coins they pay for ranch upgrades
	upgrades: { [string]: number }, -- level of each ranch upgrade (StationConfig.UPGRADES), 0 = not bought
	eggs: { HeldEgg }, -- bought eggs, oldest first: some hatching (the Hatchery says how many), the rest in the egg storage
	mill: number?, -- when the Windmill was last emptied (os.time); nil without one
	fish: number, -- the Fishing Hole's bait clock (decision 0159, FishingRules.bait): 0 for a full bucket
	boosts: Boosts,
	rewards: Rewards,
	stars: string, -- the best stars won on each wave (decision 0097): character n is wave n's, "0" to "3"
	chests: number, -- star chests opened (one is due every CHEST_STARS stars)
	trades: Trades, -- trades today (UTC `day`), all time, requests off, and the history (decision 0099)
	goals: { string }, -- ids of the goals finished and paid (decision 0115, StationGoals)
	intro: boolean, -- the intro's battle is won (decision 0116, StationIntro): it never shows twice
	tour: number, -- the step of the tutorial after it (decision 0170, StationIntro.STEPS), 0 when none is left
	lesson: boolean, -- the Wheel's lesson battle is won (decision 0199, P13b, StationIntro.finishLesson): it is owed once to a save that has `intro` without it
	receipts: { string }, -- the Robux purchases granted, newest last (decision 0117): a receipt is granted once
	beta: boolean, -- the beta reward is given (decision 0117)
	notices: { string }, -- ids of the notices read (decision 0150, StationNotices)
	met: { string }, -- the animals met (decision 0118): "species/variant" keys, "lion/" for the plain species
	loan: { boss: boolean, day: number }, -- the Ranger's loan (decision 0119, StationIntro): the wave 10 boss's is
	-- used, and the UTC day of the last one
	sound: Sound, -- the player's volumes (decision 0122)
	assist: boolean, -- the Wheel's QTE assist (decision 0199, P14b): the person's QTE windows are wider, read by the judge from the save
	calm: boolean, -- the Wheel's reduce flashing (decision 0199, P14c): no camera shake, screen flashes or pulsing on its stage
	herd: number, -- when the ranch animals' coins were last collected (os.time, decision 0124)
	cards: { [string]: number }, -- Rumble Turns' cards owned (decision 0167 F): how many of each of RumbleData.CARD_KINDS
	reels: { [string]: number }, -- the Wheel's permanent reel cards owned (decision 0199, P11b): how many of each of REEL_IDS
	run: Run?, -- the campaign run to resume (decision 0167 H, RumbleCampaign); nil when there is none
	-- the campaign battles whose replay share was banked on UTC `day` (decision 0168, RumbleCampaign.bank: a level
	-- banks once a day): their numbers, each once; a new day starts the list again
	banked: { day: number, list: { number } },
	-- campaign levels won, all time (decision 0168, batch 4: the goal "Win 3 battles" counts them; `best` moves only
	-- when a region's boss falls). A save from before it has 0.
	won: number,
	bounty: number, -- the UTC day whose daily bounty was claimed (decision 0174, RumbleCampaign.claim); 0: none
	-- decision 0180: when each ground's minigame last took time off the training, and the Fossil Digs started on UTC
	-- day `dug.day`
	played: { [string]: number },
	dug: { day: number, n: number, eggs: number }, -- (eggs: Dino Eggs found that day, decision 0182)
	families: { string }, -- species whose family reward is claimed (decision 0178, StationRewards)
	codes: { string }, -- reward codes redeemed, as StationRewards.codeKey writes them (decision 0178)
	tower: { week: number, best: number }?, -- the weekly tower's best floor, and its week (RumbleCampaign.climbed)
}
-- Music and effects volume, 0 to SOUND_STEPS each, and mute (decision 0122). Display only.
export type Sound = { music: number, effects: number, mute: boolean }
StationProgress.SOUND_STEPS = 10

-- Animals met (decision 0118): what the Animals window's Seen tab draws from. `meet` adds a version once (a
-- species, or a species and one of its variants); anything not in StationConfig is left out, so the list is
-- never longer than the versions there are. Owning an animal meets it (hatched, given, granted, traded).
local VERSIONS = 0
for _, sp in StationConfig.SPECIES do
	VERSIONS += 1 + #sp.variants
end
StationProgress.MAX_MET = VERSIONS
function StationProgress.metKey(s: string, v: string?): string
	return `{s}/{v or ""}`
end
function StationProgress.meet(p: Profile, s: string, v: string?): Profile
	local key = StationProgress.metKey(s, v)
	if table.find(p.met, key) == nil and StationRules.versionStats(s, v) ~= nil and #p.met < VERSIONS then
		p.met = table.clone(p.met)
		table.insert(p.met, key)
	end
	return p
end

-- The content version (beta blocker 6, SHANNON's pick A): bump it with every release that adds species, variants,
-- eggs or coats. A server never loads a save whose `version` is above its own (`tooNew`, kit SaveStore): it would
-- strip what it does not know. A save is stamped with the version of the server that last wrote it.
StationProgress.VERSION = 26 -- 26: the Wheel's access settings, assist and calm (decision 0199, P14b); 25: the Wheel's lesson flag (decision 0199, P13b); 24: the permanent reel cards (decision 0199, P11b); 23: the Shark Jackal (decision 0201); 22: the Anglerfish Rhino (decision 0200); 21: the Lionfish Lion (decision 0197); 20: the Ocean Egg and the Orca Elephant (decision 0196); 19: the Diplo Giraffe (decision 0195); 18: the Ptero Flamingo (decision 0194); 17: the Carno Cheetah (decision 0193); 16: the Frill Meerkat (decision 0192); 15: the Stego Tortoise (decision 0191); 14: the Raptor Jackal (decision 0190); 13: the Dino Lion (decision 0187); 12: the Ankylo Rhino (decision 0184); 11: the Dino Egg (decision 0182); 10: claimed families, redeemed codes and the tower's best (decisions 0178, 0179); 9: Rumble Turns' cards and its kept run (decision 0167); 8: the Fishing Hole (decision 0159); 7: the War Camp (decision 0145); 6: twelve new variants (decision 0136); 5: star levels to 140 (decision 0123); 2: goals and the intro (decisions 0115, 0116); 3: the eternal pair (decision 0117); 4: met
-- and the Ranger's loan (0118, 0119)
StationProgress.START_COINS = 300 -- three Meadow eggs: a first team
StationProgress.MAX_COINS = 1e15
StationProgress.MAX_ANIMALS = 100 -- the most a save can hold; the Barn sets how many a player may keep
StationProgress.MAX_SAMPLES = 1e9
-- The most eggs a save can hold hatching and stored: the top of the Hatchery and of the Egg Cellar,
-- which set how many a player may have (decision 0072). A save is never cut down to fit a level.
StationProgress.MAX_EGGS = 10
StationProgress.MAX_STORED = 48
StationProgress.MILL_HOURS = 8 -- the Windmill holds this many hours of coins: then it is full and stops
StationProgress.TEAM_SIZE = LevelRules.TEAM_SIZE
StationProgress.MAX_XP = 1e12
StationProgress.XP_STEP = 25 -- total XP for player level n is XP_STEP x (n - 1)^2

local MAX_TIME = 1e12
StationProgress.MAX_WINDOWS = 16 -- boost windows a save keeps (the oldest go)
StationProgress.MAX_PENDING = 20 -- eggs won that wait for room
StationProgress.MAX_STAR_WAVES = 5000 -- waves a save keeps stars for
StationProgress.TRADE_LOG = 40 -- finished trades a save remembers (the menu shows the newest 20)
StationProgress.CHEST_STARS = 15
StationProgress.QUICK_SECONDS = 5 -- how long a starter egg takes to hatch
StationProgress.MAX_GOALS = 128 -- goal ids a save keeps (StationGoals has 21, 41 before the boss goals ended at region 10, and 20 level rewards)
StationProgress.MAX_NOTICES = 100 -- read notices a save remembers, newest last
StationProgress.MAX_RECEIPTS = 200 -- Robux purchases a save remembers (Roblox re-sends a receipt within days)
StationProgress.MAX_CODES, StationProgress.CODE_LENGTH = 100, 24 -- redeemed codes a save keeps (then no more)
-- Rumble Turns (decision 0167): the most cards of one kind a save holds, the nine starter cards that come with the
-- starter eggs, how long a run left without backing out is kept, and the most cards a kept hand can hold.
StationProgress.MAX_CARDS = 99
StationProgress.STARTER_CARDS = { a1 = 3, d1 = 3, u1 = 3 } :: { [string]: number }
-- The Wheel's permanent reel cards (decision 0199, P11b): the 14 ids a save counts, each up to MAX_CARDS. Its own list and
-- not a require of `ReelCards`, so the save layer does not load the rules; `ReelCards.spec` holds it to the rules' pool
-- and `contentIds` (the content check) makes a new card a VERSION bump.
StationProgress.REEL_IDS = {
	"amp3",
	"dbl",
	"half",
	"clutch",
	"under",
	"opener",
	"ppay",
	"hunter",
	"vulture",
	"steady",
	"slow",
	"net",
	"cheer",
	"pass",
} :: { string }
StationProgress.RUN_SECONDS = 3600
StationProgress.MAX_HAND = RumbleData.HAND_START + RumbleData.PICKS * (RumbleData.LEVELS - 1)
local KEEP = 30 * 86400 -- a boost window ended longer ago than this no longer matters

local NO_CARDS: { [string]: number } = {}
for _, kind in RumbleData.CARD_KINDS do
	NO_CARDS[kind] = 0
end
local NO_REELS: { [string]: number } = {}
for _, id in StationProgress.REEL_IDS do
	NO_REELS[id] = 0
end

function StationProgress.defaults(now: number): Profile
	return {
		version = StationProgress.VERSION,
		coins = StationProgress.START_COINS,
		nextId = 1,
		animals = {},
		team = {},
		best = 0,
		xp = 0,
		samples = 0,
		upgrades = {},
		eggs = {},
		fish = 0,
		boosts = { hatch = {}, train = {} },
		rewards = {
			day = 0,
			week = 0,
			weekDays = 0,
			weekGot = 0,
			month = 0,
			monthDays = 0,
			monthGot = {},
			spinDay = 0,
			spins = 0,
			pity = 0,
			pending = {},
		},
		stars = "",
		chests = 0,
		trades = { day = 0, count = 0, total = 0, off = false, log = {} },
		goals = {},
		intro = false,
		tour = 0,
		lesson = false,
		receipts = {},
		beta = false,
		notices = {},
		met = {},
		loan = { boss = false, day = 0 },
		sound = { music = StationProgress.SOUND_STEPS, effects = StationProgress.SOUND_STEPS, mute = false },
		assist = false,
		calm = false,
		herd = now or 0,
		cards = table.clone(NO_CARDS),
		reels = table.clone(NO_REELS),
		banked = { day = 0, list = {} },
		won = 0,
		bounty = 0,
		played = {},
		dug = { day = 0, n = 0, eggs = 0 },
		families = {},
		codes = {},
	}
end

-- Add `cards` (a count for each kind) to those `p` owns, each kind up to MAX_CARDS; an unknown kind is left out.
function StationProgress.addCards(p: Profile, cards: { [string]: number }): Profile
	p.cards = table.clone(p.cards)
	for _, kind in RumbleData.CARD_KINDS do
		local n = math.max(0, math.floor(cards[kind] or 0))
		p.cards[kind] = math.min(StationProgress.MAX_CARDS, (p.cards[kind] or 0) + n)
	end
	return p
end

-- Reel cards won (decision 0199, P11c): one more of each id in `ids` (a chest's cards, the same id more than once is
-- more than one), kept at MAX_CARDS; an id that is not one of REEL_IDS is dropped. As `addCards`, the table is cloned
-- first, because a snapshot shares it.
function StationProgress.addReels(p: Profile, ids: { string }): Profile
	local reels = table.clone(p.reels)
	for _, id in ids do
		if NO_REELS[id] ~= nil then
			reels[id] = math.min(StationProgress.MAX_CARDS, (reels[id] or 0) + 1)
		end
	end
	p.reels = reels
	return p
end

-- What ranch upgrade `id` gives `p` now: animals training at once ("house"), animals kept
-- ("barn"), training speed in percent ("grounds"), eggs hatching at once ("hatchery"), eggs stored
-- ("cellar"), hatching speed in percent ("brooder"), coins an hour ("windmill"), wave coins in
-- percent ("lodge"), the Titan's stats in a wave in percent ("den"), and the War Camp's attack, health and power
-- charge in a wave in percent ("armory", "banners", "drums").
function StationProgress.value(p: Profile, id: string): number
	local u = StationConfig.upgrade(id) :: StationConfig.Upgrade
	local level = p.upgrades[id] or 0
	return if level > 0 then u.levels[level].value else u.base
end

-- Total XP needed to be player level `level` (level 1 needs none, level 15 needs 4,900).
function StationProgress.xpFor(level: number): number
	return StationProgress.XP_STEP * (level - 1) ^ 2
end

-- The player's level. XP comes from everything the player does: so far hatching eggs and every
-- stat level a creature gains. Not the same as a stat level or a wave.
function StationProgress.playerLevel(p: Profile): number
	return math.floor(math.sqrt(p.xp / StationProgress.XP_STEP)) + 1
end

local function int(x: any, lo: number, hi: number, fallback: number): number
	if type(x) ~= "number" or x ~= x then
		return fallback
	end
	return math.clamp(math.floor(x), lo, hi)
end

-- A stored number for every stat, clamped. A missing or bad one takes the fallback, so a save
-- written before a stat existed keeps its animals instead of losing them.
local function cleanStats(x: any, lo: number, hi: number, fallback: Stats): Stats
	local out = {} :: any
	for _, stat in StationConfig.STATS do
		local n = if type(x) == "table" then x[stat] else nil
		out[stat] = if type(n) == "number" and n == n then math.clamp(n, lo, hi) else (fallback :: any)[stat]
	end
	return out :: Stats
end

-- The fields of a stored animal that are its own (species, variant, stats, stat levels), cleaned;
-- nil when the species is unknown.
local function owned(a: any): StationRules.Owned?
	if type(a) ~= "table" or type(a.s) ~= "string" or StationConfig.species(a.s) == nil then
		return nil
	end
	local v = if type(a.v) == "string" and StationConfig.variant(a.s, a.v) then a.v else nil
	local version = StationRules.versionStats(a.s, v) :: Stats
	local stats = cleanStats(a.stats, StationConfig.STAT_MIN, StationConfig.STAT_MAX, version)
	for _, stat in StationConfig.STATS do
		(stats :: any)[stat] = math.floor((stats :: any)[stat])
	end
	local trained = if type(a.trained) == "table"
		then cleanStats(a.trained, 0, StationConfig.MAX_LEVEL, StationRules.ZERO)
		else nil
	local coat = if type(a.coat) == "string" and StationConfig.coat(a.coat)
		then a.coat
		elseif a.rainbow == true then "rainbow"
		else nil
	return {
		s = a.s,
		v = v,
		stats = stats,
		trained = trained,
		coat = coat,
		rainbow = if coat == "rainbow" then true else nil,
	}
end

function StationProgress.isTitan(a: Animal): boolean
	return StationRules.role(a :: any) == StationConfig.TITAN
end

-- A stored campaign run (decision 0167 H): every field of the right type and in range and not older than
-- RUN_SECONDS, or no run at all. A run is never repaired: one bad field drops it.
local function cleanRun(x: any, now: number?): Run?
	if type(x) ~= "table" then
		return nil
	end
	local function real(v: any, lo: number, hi: number): boolean
		return type(v) == "number" and v >= lo and v <= hi -- (NaN is neither)
	end
	local function whole(v: any, lo: number, hi: number): boolean
		return real(v, lo, hi) and v == math.floor(v)
	end
	local function list(v: any, lo: number, hi: number, ok: (any) -> boolean): boolean
		if type(v) ~= "table" or #v < lo or #v > hi then
			return false
		end
		local n = 0
		for _, e in v do
			n += 1
			if not ok(e) then
				return false
			end
		end
		return n == #v -- nothing but the list
	end
	local good = whole(x.stage, 1, #RumbleData.STAGES)
		and whole(x.level, 1, RumbleData.LEVELS)
		and whole(x.seed, 1, 2147483646)
		and whole(x.at, 0, MAX_TIME)
		and real(x.points, 0, 1e7)
		and whole(x.sets, 0, 1e5)
		and real(x.charge, 0, RumbleData.CHARGE[#RumbleData.CHARGE].at)
		and list(x.hp, 1, StationProgress.TEAM_SIZE + 1, function(v)
			return real(v, 0, 1)
		end)
		and list(x.hand, 0, StationProgress.MAX_HAND, function(v)
			return type(v) == "string" and table.find(RumbleData.CARD_KINDS, v) ~= nil
		end)
		and list(x.stars, x.level - 1, x.level - 1, function(v) -- one for every level won so far
			return whole(v, 1, 3)
		end)
	if not good or (now ~= nil and now - x.at > StationProgress.RUN_SECONDS) then
		return nil
	end
	return {
		stage = x.stage,
		level = x.level,
		seed = x.seed,
		hp = table.clone(x.hp),
		hand = table.clone(x.hand),
		points = x.points,
		sets = x.sets,
		charge = x.charge,
		stars = table.clone(x.stars),
		retry = if x.retry == true then true else nil, -- (its second go at the boss: RumbleCampaign.lost)
		at = math.min(x.at, now or MAX_TIME), -- never ahead of the clock
	}
end

-- A stored record in any shape becomes a valid profile: unknown animals dropped, missing stats
-- filled from the animal's version, numbers clamped, the team and training rebuilt to the rules.
function StationProgress.sanitize(record: any, now: number?): Profile
	local p = StationProgress.defaults(now or 0)
	if type(record) ~= "table" then
		return p
	end
	p.coins = int(record.coins, 0, StationProgress.MAX_COINS, p.coins)
	p.best = int(record.best, 0, 1e9, 0)
	p.xp = int(record.xp, 0, StationProgress.MAX_XP, 0)
	p.samples = int(record.samples, 0, StationProgress.MAX_SAMPLES, 0)
	for _, u in StationConfig.UPGRADES do
		local stored = if type(record.upgrades) == "table" then record.upgrades[u.id] else nil
		p.upgrades[u.id] = int(stored, 0, #u.levels, 0)
	end
	if StationProgress.value(p, "windmill") > 0 then -- never ahead of the clock: it would not pay until then
		p.mill = math.min(int(record.mill, 0, MAX_TIME, now or 0), now or MAX_TIME)
	end
	p.fish = math.min(int(record.fish, 0, MAX_TIME, 0), now or MAX_TIME) -- never ahead of the clock either
	local slots = StationProgress.value(p, "house")
	local ids: { [number]: Animal } = {}
	local maxId = 0
	local training = 0
	local taken: { [string]: boolean } = {} -- a station trains one animal: a save from before that rule keeps the first
	if type(record.animals) == "table" then
		for _, a in record.animals do
			if #p.animals >= StationProgress.MAX_ANIMALS then
				break
			end
			local own = owned(a)
			local id = if own then int(a.id, 1, 1e12, 0) else 0
			if own == nil or id == 0 or ids[id] then
				continue
			end
			local animal: Animal = {
				id = id,
				s = own.s,
				v = own.v,
				stats = own.stats,
				trained = own.trained,
				rainbow = own.rainbow,
				coat = own.coat,
				locked = if a.locked == true then true else nil,
			}
			if type(a.at) == "string" and StationConfig.station(a.at) and training < slots and not taken[a.at] then
				taken[a.at] = true
				animal.at = a.at
				animal.since = int(a.since, 0, MAX_TIME, now or 0)
				animal.slot = if type(a.slot) == "number" then int(a.slot, 0, StationProgress.TEAM_SIZE, 0) else nil
				training += 1
			end
			ids[id] = animal
			maxId = math.max(maxId, id)
			table.insert(p.animals, animal)
		end
	end
	p.nextId = math.max(int(record.nextId, 1, 1e12, 1), maxId + 1)
	if type(record.eggs) == "table" then
		for _, e in record.eggs do
			local animal = if type(e) == "table" then owned(e.animal) else nil
			local room = #p.eggs < StationProgress.MAX_EGGS + StationProgress.MAX_STORED
			if animal and type(e.egg) == "string" and StationConfig.egg(e.egg) and room then
				local started = type(e.since) == "number" and StationProgress.hatching(p) < StationProgress.MAX_EGGS
				local since = if started then int(e.since, 0, MAX_TIME, now or 0) else nil
				local quick = e.quick == true
				table.insert(p.eggs, {
					egg = e.egg,
					since = since,
					animal = animal,
					quick = if quick then true else nil,
					warm = if since
							and not quick
							and type(e.warm) == "number"
							and e.warm > 0
						then math.min(StationProgress.BROOD_CAP, e.warm)
						else nil,
					tended = if since
							and not quick
							and type(e.tended) == "number"
						then int(e.tended, 0, MAX_TIME, 0)
						else nil,
				})
			end
		end
	end
	if type(record.team) == "table" then
		for _, id in record.team do
			local a = if type(id) == "number" then ids[id] else nil
			if
				a
				and a.at == nil
				and not StationProgress.isTitan(a)
				and not table.find(p.team, id)
				and #p.team < StationProgress.TEAM_SIZE
			then
				table.insert(p.team, id)
			end
		end
	end
	local t = if type(record.titan) == "number" then ids[record.titan] else nil
	if t and t.at == nil and StationProgress.isTitan(t) then
		p.titan = t.id
	end
	local boosts = if type(record.boosts) == "table" then record.boosts else {}
	for _, kind in { "hatch", "train" } do
		local list = boosts[kind]
		local kept = (p.boosts :: any)[kind]
		if type(list) == "table" then
			for _, w in list do
				local from = if type(w) == "table" then int(w.from, 0, MAX_TIME, -1) else -1
				local to = if type(w) == "table" then int(w.to, 0, MAX_TIME, -1) else -1
				if from >= 0 and to > from and to - from <= KEEP and to >= (now or 0) - KEEP then
					table.insert(kept, { from = from, to = to })
				end
			end
		end
		while #kept > StationProgress.MAX_WINDOWS do
			table.remove(kept, 1)
		end
	end
	local r = if type(record.rewards) == "table" then record.rewards else {}
	local w = p.rewards
	w.day = int(r.day, 0, 1e7, 0)
	w.week = int(r.week, 0, 1e7, 0)
	w.weekDays = int(r.weekDays, 0, 7, 0)
	w.weekGot = int(r.weekGot, 0, w.weekDays, 0)
	w.month = int(r.month, 0, 1e6, 0)
	w.monthDays = int(r.monthDays, 0, 31, 0)
	if type(r.monthGot) == "table" then
		for _, d in r.monthGot do
			if type(d) == "number" and d == math.floor(d) and d >= 1 and d <= 31 and not table.find(w.monthGot, d) then
				table.insert(w.monthGot, d)
			end
		end
	end
	w.spinDay = int(r.spinDay, 0, 1e7, 0)
	w.spins = int(r.spins, 0, 1000, 0)
	w.pity = int(r.pity, 0, 1e6, 0)
	if type(r.pending) == "table" then
		for _, e in r.pending do
			local animal = if type(e) == "table" then owned(e.animal) else nil
			local room = #w.pending < StationProgress.MAX_PENDING
			if animal and type(e.egg) == "string" and StationConfig.egg(e.egg) and room then
				table.insert(w.pending, { egg = e.egg, animal = animal })
			end
		end
	end
	if type(record.stars) == "string" then
		p.stars = string.sub(string.gsub(record.stars, "[^0-3]", "0"), 1, StationProgress.MAX_STAR_WAVES)
	end
	p.chests = int(record.chests, 0, 1e6, 0)
	p.won = int(record.won, 0, 1e9, 0)
	p.bounty = int(record.bounty, 0, 1e7, 0)
	local played = if type(record.played) == "table" then record.played else {}
	for _, st in StationConfig.STATIONS do
		if played[st.id] ~= nil then -- never ahead of the clock
			p.played[st.id] = math.min(int(played[st.id], 0, MAX_TIME, 0), now or MAX_TIME)
		end
	end
	local dug = if type(record.dug) == "table" then record.dug else {}
	p.dug = { day = int(dug.day, 0, 1e7, 0), n = int(dug.n, 0, 1000, 0), eggs = int(dug.eggs, 0, 1000, 0) }
	if type(record.tower) == "table" then
		p.tower = { week = int(record.tower.week, 0, 1e6, 0), best = int(record.tower.best, 0, 1000, 0) }
	end
	for _, id in if type(record.families) == "table" then record.families else {} do
		if type(id) == "string" and StationConfig.species(id) and not table.find(p.families, id) then
			table.insert(p.families, id)
		end
	end
	for _, key in if type(record.codes) == "table" then record.codes else {} do
		local short = type(key) == "string" and #key <= StationProgress.CODE_LENGTH
		if short and not table.find(p.codes, key) and #p.codes < StationProgress.MAX_CODES then
			table.insert(p.codes, key)
		end
	end
	-- the intro: done when the save says so, and for a save from before it that has already played
	p.intro = record.intro == true or (record.intro == nil and (#p.animals > 0 or #p.eggs > 0 or p.best > 0))
	p.tour = if p.intro then int(record.tour, 0, 100, 0) else 0 -- (a save from before the tutorial has finished it)
	-- the Wheel's lesson (decision 0199, P13b): only a save that has the intro can have won it, and a save from before it
	-- has not (nothing is granted by reading one: the lesson is owed once, StationIntro.lessonOwed)
	p.lesson = p.intro and record.lesson == true
	local seen: { [string]: boolean } = {}
	for _, id in if type(record.goals) == "table" then record.goals else {} do -- which ids exist is StationGoals' business
		if type(id) == "string" and #id <= 16 and not seen[id] and #p.goals < StationProgress.MAX_GOALS then
			seen[id] = true
			table.insert(p.goals, id)
		end
	end
	for _, key in if type(record.receipts) == "table" then record.receipts else {} do
		if type(key) == "string" and #key <= 64 and table.find(p.receipts, key) == nil then
			table.insert(p.receipts, key)
		end
	end
	while #p.receipts > StationProgress.MAX_RECEIPTS do
		table.remove(p.receipts, 1)
	end
	p.beta = record.beta == true
	for _, id in if type(record.notices) == "table" then record.notices else {} do -- which ids exist is StationNotices' business
		if type(id) == "string" and #id <= 16 and table.find(p.notices, id) == nil then
			table.insert(p.notices, id)
		end
	end
	while #p.notices > StationProgress.MAX_NOTICES do
		table.remove(p.notices, 1)
	end
	-- the animals met (decision 0118): known versions only, each once; every animal owned is met
	for _, key in if type(record.met) == "table" then record.met else {} do
		if type(key) == "string" and #key <= 64 then
			local s, v = string.match(key, "^([^/]+)/(.*)$")
			if s then
				StationProgress.meet(p, s, if v == "" then nil else v)
			end
		end
	end
	for _, a in p.animals do
		StationProgress.meet(p, a.s, a.v)
	end
	p.herd = math.min(int(record.herd, 0, MAX_TIME, now or 0), now or MAX_TIME) -- never ahead of the clock
	-- Rumble Turns' cards (decision 0167 F): known kinds, capped. A save that finished the intro before there were
	-- cards gets the starter cards here, once: from then on the save holds `cards`.
	if type(record.cards) == "table" then
		for _, kind in RumbleData.CARD_KINDS do
			p.cards[kind] = int(record.cards[kind], 0, StationProgress.MAX_CARDS, 0)
		end
	elseif p.intro then
		StationProgress.addCards(p, StationProgress.STARTER_CARDS)
	end
	-- the Wheel's reel cards (decision 0199, P11b): known ids, capped. A save from before has none, and nothing is
	-- granted for the old cards here (their conversion is the flip's).
	if type(record.reels) == "table" then
		for _, id in StationProgress.REEL_IDS do
			p.reels[id] = int(record.reels[id], 0, StationProgress.MAX_CARDS, 0)
		end
	end
	p.run = cleanRun(record.run, now)
	-- the levels banked today (decision 0168): real battle numbers, each once, so never more than there are battles;
	-- a save from before it has none
	local banked = if type(record.banked) == "table" then record.banked else {}
	local last = RumbleData.number(#RumbleData.STAGES, RumbleData.LEVELS)
	p.banked.day = int(banked.day, 0, 1e7, 0)
	for _, n in if type(banked.list) == "table" then banked.list else {} do
		local whole = type(n) == "number" and n == math.floor(n)
		if whole and n >= 1 and n <= last and not table.find(p.banked.list, n) then
			table.insert(p.banked.list, n)
		end
	end
	local loan = if type(record.loan) == "table" then record.loan else {}
	p.loan = { boss = loan.boss == true, day = int(loan.day, 0, 1e7, 0) }
	local sound = if type(record.sound) == "table" then record.sound else {}
	local steps = StationProgress.SOUND_STEPS
	p.sound = {
		music = int(sound.music, 0, steps, steps),
		effects = int(sound.effects, 0, steps, steps),
		mute = sound.mute == true,
	}
	-- the Wheel's access settings (decision 0199, P14b): only a true is on, and a save from before them has neither
	p.assist = record.assist == true
	p.calm = record.calm == true
	local stored = if type(record.trades) == "table" then record.trades else {}
	p.trades.day = int(stored.day, 0, 1e7, 0)
	p.trades.count = int(stored.count, 0, 1000, 0)
	p.trades.total = int(stored.total, 0, 1e9, 0)
	p.trades.off = stored.off == true
	if type(stored.log) == "table" then
		for _, e in stored.log do
			if
				type(e) == "table"
				and type(e.id) == "string"
				and #e.id <= 64
				and #p.trades.log < StationProgress.TRADE_LOG
			then
				local function names(list: any): { string }
					local out = {}
					for _, n in if type(list) == "table" then list else {} do
						if type(n) == "string" and #out < 8 then
							table.insert(out, string.sub(n, 1, 40))
						end
					end
					return out
				end
				table.insert(p.trades.log, {
					id = e.id,
					with = if type(e.with) == "string" then string.sub(e.with, 1, 40) else "?",
					gave = names(e.gave),
					got = names(e.got),
					at = int(e.at, 0, MAX_TIME, 0),
				})
			end
		end
	end
	return p
end

-- Stars (decision 0097): the best won on wave `wave`, all of them, and the star chests due.
function StationProgress.starsOf(p: Profile, wave: number): number
	return tonumber(string.sub(p.stars, wave, wave)) or 0
end
function StationProgress.starTotal(p: Profile): number
	local sum = 0
	for c in string.gmatch(p.stars, "%d") do
		sum += tonumber(c) :: number
	end
	return sum
end
function StationProgress.chestsDue(p: Profile): number
	return math.max(0, StationProgress.starTotal(p) // StationProgress.CHEST_STARS - p.chests)
end

-- Record `n` stars won on wave `wave`, keeping the best.
function StationProgress.setStars(p: Profile, wave: number, n: number): Profile
	if wave < 1 or wave > StationProgress.MAX_STAR_WAVES or wave ~= math.floor(wave) then
		return p
	end
	n = math.clamp(math.floor(n), 0, 3)
	if n > StationProgress.starsOf(p, wave) then
		local padded = p.stars .. string.rep("0", math.max(0, wave - #p.stars))
		p.stars = string.sub(padded, 1, wave - 1) .. tostring(n) .. string.sub(padded, wave + 1)
	end
	return p
end

-- Seconds of `windows` that fall between `from` and `to`.
local function overlap(windows: { Window }, from: number, to: number): number
	local sum = 0
	for _, w in windows do
		sum += math.max(0, math.min(to, w.to) - math.max(from, w.from))
	end
	return sum
end

-- Add `seconds` of the boost `kind` ("hatch" or "train") from `now`: it runs on from the end of one still
-- running, so two make twice as long, never twice as strong.
function StationProgress.addBoost(p: Profile, kind: string, seconds: number, now: number): Profile
	local list = (p.boosts :: any)[kind] :: { Window }
	local last = list[#list]
	if last and last.to >= now then
		list[#list] = { from = last.from, to = last.to + seconds }
	else
		table.insert(list, { from = now, to = now + seconds })
	end
	while #list > StationProgress.MAX_WINDOWS do
		table.remove(list, 1)
	end
	return p
end

-- Seconds of boost `kind` left at `now` (0 when none runs).
function StationProgress.boostLeft(p: Profile, kind: string, now: number): number
	local left = 0
	for _, w in (p.boosts :: any)[kind] :: { Window } do
		left = math.max(left, w.to - math.max(now, w.from))
	end
	return math.max(0, left)
end

function StationProgress.find(p: Profile, id: number): (number?, Animal?)
	for i, a in p.animals do
		if a.id == id then
			return i, a
		end
	end
	return nil, nil
end

-- How many of `p`'s eggs are hatching (the others wait in the egg storage).
function StationProgress.hatching(p: Profile): number
	local n = 0
	for _, e in p.eggs do
		n += if e.since then 1 else 0
	end
	return n
end

-- Whether `p` can buy `eggId` now; the code says why not.
function StationProgress.canBuy(p: Profile, eggId: string): (boolean, string?)
	local egg = StationConfig.egg(eggId)
	if egg == nil or egg.secret then -- a secret egg is never sold (decision 0182)
		return false, "egg"
	elseif egg.wave and p.best < egg.wave then -- by the best wave (decision 0132)
		return false, "locked"
	elseif #egg.odds == 0 and #egg.rare == 0 then -- kept empty for later creatures (decision 0137)
		return false, "locked"
	elseif #p.eggs >= StationProgress.value(p, "hatchery") + StationProgress.value(p, "cellar") then
		return false, "eggs_full"
	elseif p.coins < egg.price then
		return false, "coins"
	end
	return true, nil
end

-- Pay for `eggId`, earn its XP and put it in the egg storage with the animal the server rolled
-- for it (StationRules.hatch). The player chooses when it hatches (`start`) and opens it when it
-- is done (`crack`).
function StationProgress.buy(p: Profile, eggId: string, hatched: StationRules.Owned): (Profile, boolean, string?)
	local ok, code = StationProgress.canBuy(p, eggId)
	if not ok then
		return p, false, code
	end
	local egg = StationConfig.egg(eggId) :: StationConfig.Egg
	p.coins -= egg.price
	p.xp = math.min(p.xp + egg.xp, StationProgress.MAX_XP)
	local animal: StationRules.Owned = {
		s = hatched.s,
		v = hatched.v,
		stats = table.clone(hatched.stats),
		trained = if hatched.trained then table.clone(hatched.trained) else nil, -- the base levels
		rainbow = hatched.rainbow,
		coat = hatched.coat,
	}
	p.eggs = table.clone(p.eggs)
	table.insert(p.eggs, { egg = eggId, animal = animal })
	return p, true, nil
end

-- Start hatching the `k`th egg at `now`: it must be in the storage, and one of the Hatchery's nests
-- must be free.
function StationProgress.start(p: Profile, k: number, now: number): (Profile, boolean, string?)
	local e = p.eggs[k]
	if e == nil then
		return p, false, "egg"
	elseif e.since then
		return p, false, "hatching"
	elseif StationProgress.hatching(p) >= StationProgress.value(p, "hatchery") then
		return p, false, "nests_full"
	end
	p.eggs = table.clone(p.eggs)
	p.eggs[k] = { egg = e.egg, since = now, animal = e.animal, quick = e.quick }
	return p, true, nil
end

-- How many seconds `egg` takes to hatch for `p`: its own time, shortened by the Brooder. Whole seconds,
-- rounded up. The Brooder's level now counts for the whole wait, also for an egg already hatching.
StationProgress.HATCH_MULT = 1 -- every hatch time times this (decision 0131, LiveTuning)
function StationProgress.hatchSeconds(p: Profile, egg: StationConfig.Egg): number
	return math.ceil(egg.hatch * 100 * StationProgress.HATCH_MULT / StationProgress.value(p, "brooder"))
end

-- When `p`'s egg `e` can be opened (os.time; nil while it waits in storage): its hatch time from when it
-- started, but twice as fast during a hatching boost (decision 0094).
function StationProgress.dueAt(p: Profile, e: { egg: string, since: number?, warm: number? }): number?
	local egg = StationConfig.egg(e.egg)
	if egg == nil or e.since == nil then
		return nil
	end
	if (e :: any).quick then
		return (e.since :: number) + StationProgress.QUICK_SECONDS
	end
	local t, left = e.since :: number, StationProgress.hatchSeconds(p, egg)
	left = math.ceil(left * (1 - math.clamp((e :: any).warm or 0, 0, StationProgress.BROOD_CAP)))
	local windows = table.clone(p.boosts.hatch)
	table.sort(windows, function(a, b)
		return a.from < b.from
	end)
	for _, w in windows do
		if w.to > t then
			if w.from > t then -- plain time before the boost
				if left <= w.from - t then
					return t + left
				end
				left -= w.from - t
				t = w.from
			end
			local fast = w.to - t -- twice as fast in here
			if left <= 2 * fast then
				return t + math.ceil(left / 2)
			end
			left -= 2 * fast
			t = w.to
		end
	end
	return t + left
end

-- True when `p`'s egg `e` is hatching and has waited its hatch time: it can be opened.
function StationProgress.due(p: Profile, e: { egg: string, since: number? }, now: number): boolean
	local at = StationProgress.dueAt(p, e)
	return at ~= nil and now >= at
end

-- When "your animals are ready" is true (decision 0178): when the last egg still hatching is ready, else when the
-- first training animal gains its next level; at least READY_MIN seconds on. Nil: nothing is waiting.
StationProgress.READY_MIN = 1800
function StationProgress.readyAt(p: Profile, now: number): number?
	local at: number? = nil
	for _, e in p.eggs do
		local due = StationProgress.dueAt(p, e)
		if due and due > now then
			at = math.max(at or 0, due)
		end
	end
	if at == nil then
		for _, a in p.animals do
			local station = if a.at then StationConfig.station(a.at) else nil
			if station and a.at then
				local live = StationRules.train(a, a.at, StationProgress.trainedBetween(p, a.since or now, now))
				local level = StationRules.level(live, station.stat)
				if level < StationConfig.MAX_LEVEL then
					local done = if live.trained then (live.trained :: any)[station.stat] - level else 0
					local seconds = (1 - done) * StationRules.levelSeconds(level + 1)
					at = math.min(at or math.huge, now + seconds * 100 / StationProgress.value(p, "grounds"))
				end
			end
		end
	end
	return if at then math.floor(math.max(at, now + StationProgress.READY_MIN)) else nil
end

-- Open the `k`th egg: it must have finished hatching and the Barn must have room. Its animal
-- joins the collection with a new id and goes to the barn (decision 0153); only the intro's starter
-- eggs (`quick`) join the team while it has room (a Titan takes the Titan slot if it is empty).
-- Returns the animal.
function StationProgress.crack(p: Profile, k: number, now: number): (Profile, boolean, string?, Animal?)
	local e = p.eggs[k]
	if e == nil then
		return p, false, "egg", nil
	elseif not StationProgress.due(p, e, now) then
		return p, false, "not_ready", nil
	elseif #p.animals >= math.min(StationProgress.value(p, "barn"), StationProgress.MAX_ANIMALS) then
		return p, false, "full", nil
	end
	local animal: Animal = {
		id = p.nextId,
		s = e.animal.s,
		v = e.animal.v,
		stats = e.animal.stats,
		trained = e.animal.trained,
		rainbow = e.animal.rainbow,
		coat = e.animal.coat,
	}
	p.nextId += 1
	table.insert(p.animals, animal)
	StationProgress.meet(p, animal.s, animal.v)
	if e.quick then -- every other hatch goes straight to the barn (SHANNON, 2026-12-03)
		if StationProgress.isTitan(animal) then
			p.titan = p.titan or animal.id
		elseif #p.team < StationProgress.TEAM_SIZE then
			table.insert(p.team, animal.id)
		end
	end
	p.eggs = table.clone(p.eggs)
	table.remove(p.eggs, k)
	return p, true, nil, animal
end

-- Admin menu (decision 0049): add one animal of species `s` (and variant `v`) with every stat at
-- `level`, in a rainbow coat when `rainbow` is true, joining the team like a hatched one. It skips the
-- Barn's limit, not the save's.
function StationProgress.give(
	p: Profile,
	s: string,
	v: string?,
	level: number,
	coat: (boolean | string)? -- true: the rainbow coat; a coat id (StationConfig.COATS); nil or false: none
): (Profile, boolean, string?, Animal?)
	local stats = StationRules.versionStats(s, v)
	local coatId = if coat == true then "rainbow" elseif type(coat) == "string" then coat else nil
	if coatId and StationConfig.coat(coatId) == nil then
		return p, false, "coat", nil
	end
	if stats == nil or level ~= math.floor(level) or level < 1 or level > StationConfig.MAX_LEVEL then
		return p, false, "animal", nil
	elseif #p.animals >= StationProgress.MAX_ANIMALS then
		return p, false, "full", nil
	end
	local trained = {} :: any
	for _, stat in StationConfig.STATS do
		trained[stat] = level
	end
	local animal: Animal = {
		id = p.nextId,
		s = s,
		v = v,
		stats = stats,
		trained = trained :: Stats,
		rainbow = if coatId == "rainbow" then true else nil,
		coat = coatId,
	}
	p.nextId += 1
	table.insert(p.animals, animal)
	StationProgress.meet(p, animal.s, animal.v)
	if StationProgress.isTitan(animal) then
		p.titan = p.titan or animal.id
	elseif #p.team < StationProgress.TEAM_SIZE then
		table.insert(p.team, animal.id)
	end
	return p, true, nil, animal
end

-- Admin only (SHANNON, 2026-11-27): every egg hatching now is done at `now`, ready to open.
function StationProgress.skipHatching(p: Profile, now: number): (Profile, boolean, string?)
	p.eggs = table.clone(p.eggs)
	for k, e in p.eggs do
		local egg = StationConfig.egg(e.egg)
		if e.since and egg then
			local copy = table.clone(e)
			copy.since = math.min(e.since, now - StationProgress.hatchSeconds(p, egg) - 1) -- a starter keeps `quick`
			p.eggs[k] = copy
		end
	end
	return p, true, nil
end

-- Robux and the beta (decision 0117): grant one animal of species `s` and variant `v` for receipt `key`, once
-- (a receipt already granted changes nothing and says "granted"), in coat `coat`, every stat at BASE_MAX, joining
-- the team like a hatched one. Refused when the save is full ("full"): Roblox sends the receipt again later.
function StationProgress.grant(
	p: Profile,
	s: string,
	v: string?,
	key: string,
	coat: string?
): (Profile, boolean, string?, Animal?)
	if table.find(p.receipts, key) then
		return p, true, "granted", nil
	end
	local stats = StationRules.versionStats(s, v)
	if stats == nil or (coat ~= nil and StationConfig.coat(coat) == nil) then
		return p, false, "animal", nil
	elseif #p.animals >= StationProgress.MAX_ANIMALS then
		return p, false, "full", nil
	end
	local trained = {} :: any
	for _, stat in StationConfig.STATS do
		trained[stat] = StationConfig.BASE_MAX
	end
	local animal: Animal = {
		id = p.nextId,
		s = s,
		v = v,
		stats = stats,
		trained = trained :: Stats,
		rainbow = if coat == "rainbow" then true else nil,
		coat = coat,
	}
	p.nextId += 1
	table.insert(p.animals, animal)
	StationProgress.meet(p, animal.s, animal.v)
	if StationProgress.isTitan(animal) then
		p.titan = p.titan or animal.id
	elseif #p.team < StationProgress.TEAM_SIZE then
		table.insert(p.team, animal.id)
	end
	p.receipts = table.clone(p.receipts)
	table.insert(p.receipts, key)
	while #p.receipts > StationProgress.MAX_RECEIPTS do
		table.remove(p.receipts, 1)
	end
	return p, true, nil, animal
end

-- The beta reward (decision 0117): StationConfig.BETA_GIFT, once per save, in coat `coat`.
function StationProgress.betaGift(p: Profile, coat: string?): (Profile, boolean, string?, Animal?)
	local gift = StationConfig.BETA_GIFT
	if gift == nil or p.beta then
		return p, false, "done", nil
	end
	local q, ok, why, animal = StationProgress.grant(p, gift.s, gift.v, "beta", coat)
	if ok then
		q.beta = true
	end
	return q, ok, why, animal
end

-- The profile as the client may see it: the held eggs without the animals inside them.
-- The notice `id` is read (decision 0150): once. The caller checks the id is a real notice.
function StationProgress.readNotice(p: Profile, id: string): (Profile, boolean, string?)
	if table.find(p.notices, id) == nil then
		table.insert(p.notices, id)
		while #p.notices > StationProgress.MAX_NOTICES do
			table.remove(p.notices, 1)
		end
	end
	return p, true, nil
end

-- Set the player's volumes (decision 0122): whole steps from 0 to SOUND_STEPS.
function StationProgress.setSound(
	p: Profile,
	music: number,
	effects: number,
	mute: boolean
): (Profile, boolean, string?)
	local steps = StationProgress.SOUND_STEPS
	p.sound = { music = int(music, 0, steps, steps), effects = int(effects, 0, steps, steps), mute = mute == true }
	return p, true, nil
end

-- Set the Wheel's access settings (decision 0199, P14b): the QTE assist and reduce flashing. Both only change how the person
-- plays and sees it, and what is paid is the same either way.
function StationProgress.setAccess(p: Profile, assist: boolean, calm: boolean): (Profile, boolean, string?)
	p.assist, p.calm = assist == true, calm == true
	return p, true, nil
end

function StationProgress.public(p: Profile): any
	local copy = table.clone(p) :: any
	copy.codes = nil -- the client has no use for them
	copy.eggs = {}
	for k, e in p.eggs do
		copy.eggs[k] = { egg = e.egg, since = e.since, quick = e.quick, warm = e.warm, tended = e.tended }
	end
	copy.rewards = table.clone(p.rewards)
	copy.rewards.pending = {}
	for k, e in p.rewards.pending do
		copy.rewards.pending[k] = { egg = e.egg }
	end
	if p.run then -- a kept run's seed is the server's alone (QA sweep, SRV-6): the War Map reads its level and time
		copy.run = table.clone(p.run)
		copy.run.seed = nil
	end
	return copy
end

-- Training seconds earned in `seconds` of real time: the Training Grounds make it go faster.
function StationProgress.trainingSeconds(p: Profile, seconds: number): number
	return math.max(0, seconds) * StationProgress.value(p, "grounds") / 100
end

-- Training seconds earned from `from` to `to`: as trainingSeconds, and twice as fast during a training
-- boost (decision 0094).
function StationProgress.trainedBetween(p: Profile, from: number, to: number): number
	if to <= from then
		return 0
	end
	return StationProgress.trainingSeconds(p, (to - from) + overlap(p.boosts.train, from, to))
end

-- The next wave's first-clear pay: what the Windmill's share and the ranch animals' earnings are of (decision 0124).
local function nextPay(p: Profile): number
	return LevelRules.reward(math.min(p.best + 1, LevelRules.LAST), 0)
end

-- The Windmill's coins an hour (decisions 0073, 0124): its level's coins, or its share of the next wave's pay
-- when that is more, so it stays worth collecting late in the game. 0 without a Windmill.
function StationProgress.millRate(p: Profile): number
	local level = p.upgrades.windmill or 0
	local flat = StationProgress.value(p, "windmill")
	local u = StationConfig.upgrade("windmill")
	local share = if level > 0 and u and u.share then u.share[level] or 0 else 0
	return math.max(flat, nextPay(p) * share // 100)
end

-- How many coins the Windmill holds for `p` at `now`: its coins an hour for the time since it was last
-- emptied, also while the player was away, up to MILL_HOURS of them. Whole coins.
function StationProgress.held(p: Profile, now: number): number
	local rate = StationProgress.millRate(p)
	if rate <= 0 or p.mill == nil then
		return 0
	end
	return math.floor(rate * math.clamp(now - p.mill, 0, StationProgress.MILL_HOURS * 3600) / 3600)
end

-- Collect what the Windmill holds: the player does this at the mill (decision 0073). The time a part
-- of a coin took stays on its clock, unless it was full. Returns the coins collected.
function StationProgress.collect(p: Profile, now: number): (Profile, boolean, string?, number)
	local rate = StationProgress.millRate(p)
	if rate <= 0 then
		return p, false, "no_mill", 0
	end
	local coins = StationProgress.held(p, now)
	if coins <= 0 then
		return p, false, "mill_empty", 0
	end
	local since = p.mill :: number
	local full = now - since >= StationProgress.MILL_HOURS * 3600
	p.mill = if full then now else math.min(now, since + math.ceil(coins * 3600 / rate))
	p.coins = math.min(p.coins + coins, StationProgress.MAX_COINS)
	return p, true, nil, coins
end

-- The ranch animals' coins an hour (decision 0124): each animal not on the team, not the Titan in its slot and
-- not training earns its rarity's HERD_PERMILLE of the next wave's pay, or its HERD_FLOOR when that is more.
StationProgress.HERD_HOURS = 8
function StationProgress.herdRate(p: Profile): number
	local pay, total = nextPay(p), 0
	for _, a in p.animals do
		if not (table.find(p.team, a.id) or p.titan == a.id or a.at) then
			local r = StationRules.rarity(a :: any)
			local floor = StationConfig.HERD_FLOOR[r] or 1
			total += math.max(floor, math.floor(pay * (StationConfig.HERD_PERMILLE[r] or 0.5) / 1000))
		end
	end
	return total
end

-- What the ranch animals hold for `p` at `now`, up to HERD_HOURS of earning. Whole coins.
-- shortcut: the whole time is paid at the rate when collected, so moving animals off the team just before
-- collecting pays a little more; keep a per-change clock if that is ever farmed.
function StationProgress.herdHeld(p: Profile, now: number): number
	local seconds = math.clamp(now - p.herd, 0, StationProgress.HERD_HOURS * 3600)
	return math.floor(StationProgress.herdRate(p) * seconds / 3600)
end

-- Collect the ranch animals' coins at the Ranch House (decision 0124). Returns the coins collected.
function StationProgress.collectHerd(p: Profile, now: number): (Profile, boolean, string?, number)
	local coins = StationProgress.herdHeld(p, now)
	if coins <= 0 then
		return p, false, "herd_empty", 0
	end
	p.herd = now
	p.coins = math.min(p.coins + coins, StationProgress.MAX_COINS)
	return p, true, nil, coins
end

-- The player XP for training stat levels `from` + 1 to `to`: by the time each takes (decision 0132).
function StationProgress.trainXp(from: number, to: number): number
	local xp = 0
	for n = from + 1, to do
		xp += math.max(StationConfig.XP_STAT_LEVEL, StationRules.levelSeconds(n) // StationConfig.XP_TRAIN_SECONDS)
	end
	return xp
end

-- Add training time to every training animal up to `now`. Every stat level gained gives the
-- player XP (`trainXp`). An animal whose stat reaches MAX_LEVEL is done: it stops training and frees its place.
function StationProgress.settle(p: Profile, now: number): Profile
	for i, a in p.animals do
		if a.at and a.since then
			local st = StationConfig.station(a.at) :: StationConfig.Station
			local t = StationRules.train(a :: any, a.at, StationProgress.trainedBetween(p, a.since, now))
			local copy = table.clone(a)
			copy.trained = t.trained
			copy.since = math.max(a.since, now)
			local was, after = StationRules.level(a :: any, st.stat), StationRules.level(copy :: any, st.stat)
			p.xp = math.min(p.xp + StationProgress.trainXp(was, after), StationProgress.MAX_XP)
			if StationRules.level(copy :: any, st.stat) >= StationConfig.MAX_LEVEL then
				copy.at, copy.since = nil, nil
			end
			p.animals[i] = copy
		end
	end
	return p
end

-- What happened while the player was away (decision 0121, the welcome-back card), from the save as it was
-- last written: the stat levels each training animal has gained since (`settle` up to `now`, on a copy), the
-- eggs that have finished hatching and the coins the Windmill holds. Display only: it changes nothing.
export type Away = {
	trained: { { id: number, s: string, v: string?, stat: string, from: number, to: number } },
	eggs: number,
	mill: number,
}
function StationProgress.away(p: Profile, now: number): Away
	local copy = table.clone(p)
	copy.animals = table.clone(p.animals)
	StationProgress.settle(copy, now)
	local trained = {}
	for i, a in p.animals do
		local st = if a.at then StationConfig.station(a.at) else nil
		if st then
			local from, to = StationRules.level(a :: any, st.stat), StationRules.level(copy.animals[i] :: any, st.stat)
			if to > from then
				table.insert(trained, { id = a.id, s = a.s, v = a.v, stat = st.stat, from = from, to = to })
			end
		end
	end
	local eggs = 0
	for _, e in p.eggs do
		eggs += if StationProgress.due(p, e, now) then 1 else 0
	end
	return { trained = trained, eggs = eggs, mill = StationProgress.held(p, now) }
end

-- Put animal `id` in or out of the team. A Titan goes in the Titan slot (replacing the one
-- there). A training animal cannot join.
-- Release and fusion (SHANNON, 2026-11-24, decision 0112) ---------------------------------------------------

-- Coins for releasing an animal, by rarity; twice that with a coat.
StationProgress.RELEASE_PAY = {
	common = 10,
	uncommon = 25,
	rare = 60,
	epic = 150,
	legendary = 400,
	mythic = 1000,
	divine = 2500,
	celestial = 6000,
	secret = 15000,
	eternal = 40000, -- decision 0117
} :: { [string]: number }
StationProgress.FUSE = 4 -- this many of one animal, of one coat tier, fuse into one of the next tier

-- The coat tiers, commonest first: the coats grouped by how rare they are (StationConfig.COATS' ppm).
local function coatTiers(): { { string } }
	local byPpm: { [number]: { string } } = {}
	local order: { number } = {}
	for _, c in StationConfig.COATS do
		if byPpm[c.ppm] == nil then
			byPpm[c.ppm] = {}
			table.insert(order, c.ppm)
		end
		table.insert(byPpm[c.ppm], c.id)
	end
	table.sort(order, function(x, y)
		return x > y
	end)
	local out = {}
	for _, ppm in order do
		table.insert(out, byPpm[ppm])
	end
	return out
end
StationProgress.COAT_TIERS = coatTiers()

-- An animal's coat tier: 0 with no coat, 1 for the commonest coats, up to #COAT_TIERS (Prismatic).
function StationProgress.coatTier(a: Animal): number
	local coat = StationRules.coatOf(a :: any)
	if coat == nil then
		return 0
	end
	for k, ids in StationProgress.COAT_TIERS do
		if table.find(ids, coat.id) then
			return k
		end
	end
	return 0
end

-- Why animal `a` of `p` cannot be released or fused, or nil.
local function busy(p: Profile, a: Animal): string?
	if table.find(p.team, a.id) or p.titan == a.id then
		return "in_team"
	elseif a.at then
		return "training"
	elseif a.locked then
		return "animal_locked"
	end
	return nil
end

-- Release animal `id` for RELEASE_PAY coins. Never one in the team, training or locked, nor the last one.
function StationProgress.release(p: Profile, id: number): (Profile, boolean, string?)
	local i, a = StationProgress.find(p, id)
	if i == nil or a == nil then
		return p, false, "animal"
	end
	local why = busy(p, a)
	if why then
		return p, false, why
	elseif #p.animals <= 1 then
		return p, false, "last_animal"
	end
	local pay = (StationProgress.RELEASE_PAY[StationRules.rarity(a :: any)] or 0) * (if a.coat then 2 else 1)
	table.remove(p.animals, i)
	p.coins = math.min(p.coins + pay, StationProgress.MAX_COINS)
	return p, true, nil
end

-- The ones among `p`'s idle animals that could fuse with `a` (the same animal, the same coat tier), `a` first.
function StationProgress.fusable(p: Profile, a: Animal): { number }
	local out = { a.id }
	local tier = StationProgress.coatTier(a)
	if tier >= #StationProgress.COAT_TIERS then
		return out
	end
	for _, x in p.animals do
		if x.id ~= a.id and x.s == a.s and x.v == a.v and StationProgress.coatTier(x) == tier and busy(p, x) == nil then
			table.insert(out, x.id)
		end
	end
	return out
end

-- Fuse FUSE animals `ids` (the same animal, the same coat tier, all idle) into the first of them, wearing `coat`
-- (one of the next tier's: the server picks it) with each stat level the average of the four, rounded down.
function StationProgress.fuse(p: Profile, ids: { number }, coat: string): (Profile, boolean, string?)
	if #ids ~= StationProgress.FUSE then
		return p, false, "fuse_count"
	end
	local them: { Animal } = {}
	for k, id in ids do
		local _, a = StationProgress.find(p, id)
		if a == nil or table.find(ids, id) ~= k then
			return p, false, "animal"
		end
		local why = busy(p, a)
		if why then
			return p, false, why
		end
		table.insert(them, a)
	end
	local first = them[1]
	local tier = StationProgress.coatTier(first)
	for _, a in them do
		if a.s ~= first.s or a.v ~= first.v or StationProgress.coatTier(a) ~= tier then
			return p, false, "fuse_mismatch"
		end
	end
	local next = StationProgress.COAT_TIERS[tier + 1]
	if next == nil then
		return p, false, "fuse_top"
	elseif not table.find(next, coat) then
		return p, false, "coat"
	end
	local trained = {}
	for _, stat in StationConfig.STATS do
		local sum = 0
		for _, a in them do
			sum += StationRules.level(a :: any, stat)
		end
		trained[stat] = sum // #them
	end
	local copy = table.clone(first)
	copy.coat, copy.rainbow, copy.trained = coat, if coat == "rainbow" then true else nil, trained :: any
	local kept = {}
	for _, a in p.animals do
		if a.id == first.id then
			table.insert(kept, copy)
		elseif not table.find(ids, a.id) then
			table.insert(kept, a)
		end
	end
	p.animals = kept
	return p, true, nil
end

function StationProgress.toggleTeam(p: Profile, id: number): (Profile, boolean, string?)
	local _, a = StationProgress.find(p, id)
	if a == nil then
		return p, false, "animal"
	end
	if StationProgress.isTitan(a) then
		if p.titan == id then
			p.titan = nil
		elseif a.at then
			return p, false, "training"
		else
			p.titan = id
		end
		return p, true, nil
	end
	local at = table.find(p.team, id)
	if at then
		table.remove(p.team, at)
		return p, true, nil
	elseif a.at then
		return p, false, "training"
	elseif #p.team >= StationProgress.TEAM_SIZE then
		return p, false, "team_full"
	end
	table.insert(p.team, id)
	return p, true, nil
end

-- Animal `id` takes team member `out`'s place, in one change (a hatch's "Swap into my team": QA sweep, HUD-12). Not a
-- Titan (its slot is `toggleTeam`'s), not one that is training, not one already in the team.
function StationProgress.swapTeam(p: Profile, id: number, out: number): (Profile, boolean, string?)
	local _, a = StationProgress.find(p, id)
	local at = table.find(p.team, out)
	if a == nil or at == nil or StationProgress.isTitan(a) or table.find(p.team, id) then
		return p, false, "animal"
	elseif a.at then
		return p, false, "training"
	end
	p.team[at] = id
	return p, true, nil
end

-- Start animal `id` training at `stationId` (it leaves the team), or move it to another station.
-- A station trains one animal at a time (decision 0066).
function StationProgress.train(p: Profile, id: number, stationId: string, now: number): (Profile, boolean, string?)
	local i, a = StationProgress.find(p, id)
	local st = StationConfig.station(stationId)
	if i == nil or a == nil then
		return p, false, "animal"
	elseif st == nil then
		return p, false, "station"
	elseif StationRules.level(a :: any, st.stat) >= StationConfig.MAX_LEVEL then
		return p, false, "maxed"
	end
	for _, x in p.animals do
		if x.id ~= id and x.at == stationId then
			return p, false, "station_busy"
		end
	end
	if a.at == nil then
		local n = 0
		for _, x in p.animals do
			n += if x.at then 1 else 0
		end
		if n >= StationProgress.value(p, "house") then
			return p, false, "train_full"
		end
	end
	p = StationProgress.settle(p, now)
	local copy = table.clone(p.animals[i])
	copy.at, copy.since = stationId, now
	local t = table.find(p.team, id)
	if t then
		table.remove(p.team, t)
		copy.slot = t
	end
	if p.titan == id then
		p.titan = nil
		copy.slot = 0
	end
	p.animals[i] = copy
	return p, true, nil
end

-- Stop animal `id` training, keeping the levels and progress it earned.
function StationProgress.stop(p: Profile, id: number, now: number): (Profile, boolean, string?)
	local i, a = StationProgress.find(p, id)
	if i == nil or a == nil then
		return p, false, "animal"
	elseif a.at == nil then
		return p, false, "idle"
	end
	p = StationProgress.settle(p, now)
	local copy = table.clone(p.animals[i])
	local slot = copy.slot
	copy.at, copy.since, copy.slot = nil, nil, nil
	p.animals[i] = copy
	-- back where it left from (SHANNON, 2026-11-24), if that place is free
	if slot == 0 and p.titan == nil then
		p.titan = id
	elseif slot and slot > 0 and #p.team < StationProgress.TEAM_SIZE and not table.find(p.team, id) then
		table.insert(p.team, math.min(slot, #p.team + 1), id)
	end
	return p, true, nil
end

-- A ground's minigame pays once every PLAY_EVERY seconds (decision 0180).
StationProgress.PLAY_EVERY = 3600

-- A minigame at `stationId` was played at `now` and earned `cut` seconds (TrainGames.grade): the animal training
-- there is that much further on. Refused with no animal there. Also returns the seconds taken off: 0 for a run
-- that earned none, or while the ground's hour has not passed.
function StationProgress.play(
	p: Profile,
	stationId: string,
	cut: number,
	now: number
): (Profile, boolean, string?, number)
	for i, a in p.animals do
		if a.at == stationId and a.since then
			if cut <= 0 or now - (p.played[stationId] or 0) < StationProgress.PLAY_EVERY then
				return p, true, nil, 0
			end
			local copy = table.clone(a)
			copy.since = math.max(0, a.since - cut)
			p.animals[i] = copy
			p.played = table.clone(p.played)
			p.played[stationId] = now
			return p, true, nil, cut
		end
	end
	return p, false, "not_training", 0
end

-- Turn the Egg (decision 0202): a run on the `k`th egg, which is hatching, earned `warm` (BroodGames.grade): that share
-- of its hatch time comes off, to BROOD_CAP in all, and each egg may be turned once every BROOD_EVERY seconds. A share,
-- not seconds, so a boost window or the Brooder counts as for the rest of the wait (`dueAt`). With `warm` 0 nothing
-- changes: this only asks whether the egg may be turned. Also returns the share taken.
StationProgress.BROOD_CAP = 0.3
StationProgress.BROOD_EVERY = 1800
function StationProgress.brood(p: Profile, k: number, warm: number, now: number): (Profile, boolean, string?, number)
	local e = p.eggs[k]
	if e == nil or e.since == nil then
		return p, false, "brood_egg", 0
	elseif e.quick then
		return p, false, "brood_quick", 0
	elseif StationProgress.due(p, e, now) then
		return p, false, "brood_ready", 0
	elseif now - (e.tended or 0) < StationProgress.BROOD_EVERY then
		return p, false, "brood_wait", 0
	elseif (e.warm or 0) >= StationProgress.BROOD_CAP then
		return p, false, "brood_full", 0
	end
	local took = math.clamp(warm, 0, StationProgress.BROOD_CAP - (e.warm or 0))
	if took <= 0 then
		return p, true, nil, 0
	end
	local copy = table.clone(e)
	copy.warm, copy.tended = (e.warm or 0) + took, now
	p.eggs = table.clone(p.eggs)
	p.eggs[k] = copy
	return p, true, nil, took
end

-- Count a Fossil Dig started on UTC day `day` (StationRewards.day). There is no limit: only the day's first
-- DigRules.PER_DAY pay coins (decision 0182).
function StationProgress.startDig(p: Profile, day: number): (Profile, boolean, string?)
	local today = p.dug.day == day
	p.dug =
		{ day = day, n = math.min(1000, (if today then p.dug.n else 0) + 1), eggs = if today then p.dug.eggs else 0 }
	return p, true, nil
end

-- The Dino Eggs `p` has dug up on UTC day `day`.
function StationProgress.dugEggs(p: Profile, day: number): number
	return if p.dug.day == day then p.dug.eggs else 0
end

function StationProgress.dugEgg(p: Profile, day: number)
	local today = p.dug.day == day
	p.dug = { day = day, n = if today then p.dug.n else 0, eggs = StationProgress.dugEggs(p, day) + 1 }
end

-- Whether `p` can buy the next level of ranch upgrade `id` now; the code says why not.
function StationProgress.canUpgrade(p: Profile, id: string): (boolean, string?)
	local u = StationConfig.upgrade(id)
	if u == nil then
		return false, "upgrade"
	end
	local cost = u.levels[(p.upgrades[id] or 0) + 1]
	if cost == nil then
		return false, "top"
	elseif p.coins < cost.coins then
		return false, "coins"
	elseif p.samples < cost.samples then
		return false, "samples"
	end
	return true, nil
end

-- Buy the next level of ranch upgrade `id`. Training is settled first, so time already spent
-- counts at the old speed.
function StationProgress.upgrade(p: Profile, id: string, now: number): (Profile, boolean, string?)
	local ok, code = StationProgress.canUpgrade(p, id)
	if not ok then
		return p, false, code
	end
	p = StationProgress.settle(p, now)
	if id == "windmill" then
		p = (StationProgress.collect(p, now)) -- what it holds is paid first, at the rate it was earned at
	end
	local level = (p.upgrades[id] or 0) + 1
	local cost = (StationConfig.upgrade(id) :: StationConfig.Upgrade).levels[level]
	p.coins -= cost.coins
	p.samples -= cost.samples
	p.upgrades = table.clone(p.upgrades)
	p.upgrades[id] = level
	if id == "windmill" then
		p.mill = now -- it starts to fill from now, at its new rate
	end
	return p, true, nil
end

-- Whether `p` can send its team at wave `level` now: any wave up to one past the best cleared and
-- no further than the last (LevelRules.LAST, decision 0107), with at least one animal on the team.
-- The code says why not.
function StationProgress.canFight(p: Profile, level: number): (boolean, string?)
	if level < 1 or level > math.min(p.best + 1, LevelRules.LAST) or level ~= math.floor(level) then
		return false, "wave"
	elseif #StationProgress.fighters(p) == 0 then
		return false, "no_team"
	end
	return true, nil
end

-- With a Roblox friend in the server a battle pays a tenth more coins and XP, rounded up (decision 0175).
function StationProgress.friendly(n: number, friend: boolean?): number
	return if friend then n + (n + 9) // 10 else n
end

-- What clearing wave `level` pays `p` now: coins (the Trophy Lodge adds to them), player XP and samples.
-- `friend`: a friend of theirs is in the server.
function StationProgress.payout(p: Profile, level: number, friend: boolean?): (number, number, number)
	local coins = LevelRules.reward(level, p.best) * StationProgress.value(p, "lodge") // 100
	local pct, n = 100, 0 -- the Gilded coat (decision 0110): more XP for each on the team, up to COAT_XP_MAX
	for _, a in StationProgress.fighters(p) do
		local coat = StationRules.coatOf(a :: any)
		if coat and coat.xp and n < StationConfig.COAT_XP_MAX then
			pct, n = pct + coat.xp, n + 1
		end
	end
	return StationProgress.friendly(coins, friend),
		StationProgress.friendly(LevelRules.xp(level, p.best) * pct // 100, friend),
		LevelRules.samples(level, p.best)
end

-- `p` as if wave `level` were already cleared (its best at least `level`): what `payout` then gives is a replay's share.
-- A copy; `p` is not changed.
function StationProgress.replayed(p: Profile, level: number): Profile
	local q = table.clone(p)
	q.best = math.max(p.best, level)
	return q
end

-- Pay for clearing wave `level` (the server has decided the fight was won) and record it as the
-- best if it is. `carried` (a shared fight, decision 0108): another player opened the wave, so it may be
-- further on than this save could open alone; it is still a wave that exists, won with a team.
-- `dive` (Rift Dive once the Wheel is open, decision 0199 P12): pays a replay's share and leaves `best` where it is,
-- so that only the campaign moves it.
function StationProgress.clear(
	p: Profile,
	level: number,
	carried: boolean?,
	friend: boolean?,
	dive: boolean?
): (Profile, boolean, string?)
	local ok, code = StationProgress.canFight(p, if carried then math.min(level, p.best + 1) else level)
	if carried and (level > LevelRules.LAST or level ~= math.floor(level)) then
		ok, code = false, "wave"
	end
	if not ok then
		return p, false, code
	end
	local coins, xp, samples =
		StationProgress.payout(if dive then StationProgress.replayed(p, level) else p, level, friend)
	p.coins = math.min(p.coins + coins, StationProgress.MAX_COINS)
	p.xp = math.min(p.xp + xp, StationProgress.MAX_XP)
	p.samples = math.min(p.samples + samples, StationProgress.MAX_SAMPLES)
	if not dive then
		p.best = math.max(p.best, level)
	end
	return p, true, nil
end

-- Add `coins` and `samples` the server has decided to pay (a wave run's pot, decision 0098).
function StationProgress.earn(p: Profile, coins: number, samples: number): Profile
	p.coins = math.min(p.coins + math.max(0, math.floor(coins)), StationProgress.MAX_COINS)
	p.samples = math.min(p.samples + math.max(0, math.floor(samples)), StationProgress.MAX_SAMPLES)
	return p
end

-- The animals that fight: the team in order, then the Titan, with the stats its Den gives it. Each carries its
-- owner's War Camp (`camp`, decision 0145) once any of it is bought; both go on copies, never on the save.
function StationProgress.fighters(p: Profile): { Animal }
	local camp = {
		attack = StationProgress.value(p, "armory"),
		health = StationProgress.value(p, "banners"),
		charge = StationProgress.value(p, "drums"),
	}
	local war = camp.attack > 100 or camp.health > 100 or camp.charge > 100
	local function armed(a: Animal, boost: number?): Animal
		if not war and boost == nil then
			return a
		end
		local copy = table.clone(a) :: any
		copy.camp, copy.boost = if war then camp else nil, boost
		return copy
	end
	local out = {}
	for _, id in p.team do
		local _, a = StationProgress.find(p, id)
		if a then
			table.insert(out, armed(a))
		end
	end
	if p.titan then
		local _, a = StationProgress.find(p, p.titan)
		if a then
			local den = StationProgress.value(p, "den")
			table.insert(out, armed(a, if den > 100 then den else nil))
		end
	end
	return out
end

-- Written on every save: training is settled so the stored levels are current.
function StationProgress.snapshot(p: Profile, now: number): Profile
	return StationProgress.settle(p, now)
end

return StationProgress
