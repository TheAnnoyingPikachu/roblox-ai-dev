--!strict
-- The intro (decisions 0116 and 0158): a new player's first fights are three battles with the Professor's team on
-- loan, on the real field, that cannot be lost; each teaches part of the controls. Then the legends go home and the
-- Professor gives three starter eggs that hatch at once, any animal at all (decision 0154). Pure rules, no Roblox
-- APIs: who is lent, which battles, what each one's setup is, and what winning them gives. The save records two
-- things: that the battles are done (`intro`) and that the walk to the eggs and the ranch tour are still to do
-- (`tour`, decision 0170).

local BattleRules = require("./BattleRules")
local LevelRules = require("./LevelRules")
local Rng = require("./Rng")
local RumbleRules = require("./RumbleRules")
local StationConfig = require("./StationConfig")
local StationProgress = require("./StationProgress")
local StationRules = require("./StationRules")

local StationIntro = {}

type Profile = StationProgress.Profile

-- One of each class, and the Titan. Each has all three of its card attacks baked (PowerFlipbooks), so the first
-- card a player ever plays is a real one (QA sweep, REL-4: the Sphinx Jackal and the Gemshell Tortoise that stood
-- here are retired, StationConfig.RETIRED, and have none).
StationIntro.TEAM = {
	{ s = "jackal", v = "pharaoh_jackal" },
	{ s = "tortoise", v = "island_tortoise" },
	{ s = "flamingo", v = "phoenix_flamingo" },
	{ s = "elephant", v = "war_elephant" },
}
-- The three battles (decision 0158; SHANNON, 2026-12-03: "the professor will give you his team for a few fights"):
-- the second to fourth bosses' waves, each teaching its own `lessons` (the fight stands still for each until it is
-- done: SHANNON, 2026-12-03, "freezing the fight to let them learn"): the click, then each class's press, then the
-- shield against the Shadow Dragon. With the Professor's blessing (four times their health) and `immortal` under
-- it, each is won whatever the player does or does not press.
local function blessed(lessons: { [string]: boolean }, gain: number?): BattleRules.Setup
	-- `patient`: a press bubble stays until the player does it or the fight ends (SHANNON, 2026-11-24)
	return { clicks = true, maxHp = 4, immortal = true, patient = true, lessons = lessons, gain = gain }
end
StationIntro.FIGHTS = {
	-- the first only clicks: its meters stand still, so no press comes up before it is taught
	{ wave = 20, setup = blessed({ tap = true }, 0), teaches = "Clicking" },
	{
		wave = 30,
		setup = blessed({ ring = true, needle = true, chain = true, mash = true }),
		teaches = "Power attacks",
	},
	{ wave = 40, setup = blessed({ shield = true }), teaches = "The shield, against the Shadow Dragon" },
} :: { { wave: number, setup: BattleRules.Setup, teaches: string } }
-- The Rumble Turns intro (decision 0167 J; shown in place of FIGHTS to whoever StationConfig.RUMBLE_OPEN lets in):
-- the Professor's four again, three scripted battles of one wave each that cannot be lost, each teaching its
-- `lessons` in order (the HUD walks through them; each waits until it is done):
-- 1. three Shadow Knights. "moves": an animal's lightest move; "tap", "stop", "combo", "mash": each class's press,
--    one at a time (turn 1 is every animal's lightest move); "heavy": a heavier move has more presses. No cards (the
--    hand is empty), and the team blocks every hit by itself.
-- 2. two Shadow Knights and a Heavy Knight. "hand": the cards held; "stamina": what a card costs; "card": the
--    Attack ★ on the Jackal; "chain": every press that lands adds 1 and this card needs 3; "stars": the ★★ needs 6,
--    so heavy moves are picked to reach it; "wasted": the review shows a card whose number is not reached. The team
--    still blocks by itself.
-- 3. the Dark Drake between a Shadow Knight and an Ogre Enforcer. "dodge": the arrows of the knight's and the
--    drake's hits; "dodge_stop": the ogre's Smash, a Stop; "guard": the drake shows its Doom Slam on turn 2, so
--    Guard; "charge": RUMBLE!'s charge starts nearly full and is full from turn 2 whatever was pressed; "rumble": let
--    it go.
-- `scripted` is RumbleRules.new's (`StationIntro.rumble` makes the battle). In all three a Miss press still lands at
-- `floor` of its damage and no animal can fall, so each ends whatever is pressed (the spec plays them with every
-- press missed). Its numbers were set with a bot (decision 0167, Built).
-- The second battle's knights are sturdier and its floor higher (decision 0167, "Built: the intro"): played as its
-- lessons go (four light moves on one foe and the Attack ★, then each animal's second move on the next foe and the
-- ★★), one foe falls a turn and a third is left standing for the ★★ to finish. At 0.45 the moves cleared the field
-- first and the ★★ went back to the hand unplayed.
local function blessing(s: RumbleRules.Script): RumbleRules.Script
	s.immortal, s.health, s.floor = true, 4, s.floor or 0.4
	return s
end
StationIntro.RUMBLE = {
	{
		teaches = "Moves and presses",
		lessons = { "moves", "tap", "stop", "combo", "mash", "heavy" },
		scripted = blessing({
			foes = { "shadow_knight", "shadow_knight", "shadow_knight" },
			hand = {},
			block = true,
			hp = 0.45,
		}),
	},
	{
		teaches = "Cards and the chain",
		lessons = { "hand", "stamina", "card", "chain", "stars", "wasted" },
		scripted = blessing({
			foes = { "shadow_knight", "heavy_knight", "shadow_knight" },
			hand = { "a1", "d1", "u1", "a2" },
			block = true,
			hp = 0.78, -- knights of 105 health: four light moves (97 at best) leave one standing for the card
			floor = 0.6, -- so that every press missed still ends it in six turns
		}),
	},
	{
		teaches = "Dodges, Guard and RUMBLE!",
		lessons = { "dodge", "dodge_stop", "guard", "charge", "rumble" },
		scripted = blessing({
			foes = { "shadow_knight", "*dark_drake", "ogre_enforcer" },
			hand = {},
			charge = 90,
			ready = 3,
			hp = 0.3, -- RUMBLE! with no mash at all fells the drake from full health
		}),
	},
} :: { { teaches: string, lessons: { string }, scripted: RumbleRules.Script } }

-- What RumbleRules.new takes for battle `k` of RUMBLE (the server's Rumble.start makes the battle from these with
-- its own seed); nil when there is no such battle. Locked: no sale, no items, no combos.
function StationIntro.options(k: number): RumbleRules.Options?
	local fight = StationIntro.RUMBLE[k]
	return if fight then { scripted = fight.scripted, locked = true } else nil
end

-- Battle `k` of RUMBLE for the Professor's team (the Titan last), from `seed` (it only draws who each foe attacks
-- and the presses' keys); nil when there is no such battle.
function StationIntro.rumble(k: number, seed: number): RumbleRules.Battle?
	local opts = StationIntro.options(k)
	if opts == nil then
		return nil
	end
	local team = StationIntro.team()
	return RumbleRules.new(team, #team, {}, seed, opts)
end

-- The starter eggs (decision 0154): Meadow Eggs, already hatching when they are given, whose animals are rolled
-- from StationConfig.STARTER_EGG (every animal); at least one of the three is AT_LEAST or rarer.
StationIntro.EGG = "meadow"
StationIntro.EGGS = 3
StationIntro.AT_LEAST = "rare"
StationIntro.COINS = 300 -- with the eggs, so the first Meadow Egg can be bought at once (decision 0116, amended)

-- The loan team as fighters, each at level 1.
function StationIntro.team(): { StationRules.Owned }
	local team = {}
	for _, a in StationIntro.TEAM do
		local trained = {} :: any
		for _, stat in StationConfig.STATS do
			trained[stat] = 1
		end
		table.insert(team, {
			s = a.s,
			v = a.v,
			stats = StationRules.versionStats(a.s, a.v) :: StationConfig.Stats,
			trained = trained,
		})
	end
	return team
end

-- The Professor's loan (decision 0119; SHANNON, 2026-11-24: "Wave 10 boss, then daily", and 2026-11-25: the player
-- picks, it replaces one animal, at max level, for one wave). The first is for the first boss (LOAN_WAVE); after
-- it has been used, one a day (UTC). The legend fights in place of one of the player's own animals (a Titan for
-- the War Elephant, never a Titan for the others) for that wave only: it is never owned, only met.
StationIntro.LOAN_WAVE = LevelRules.BOSS_EVERY

function StationIntro.today(now: number): number
	return math.floor(now / 86400)
end

-- Which loan `p` may take for `wave` now: "boss", "daily" or nil.
function StationIntro.loanFor(p: Profile, wave: number, now: number): string?
	if not p.loan.boss then
		return if wave == StationIntro.LOAN_WAVE then "boss" else nil
	end
	return if p.loan.day ~= StationIntro.today(now) then "daily" else nil
end

-- Legend `k` of TEAM as the loan lends it: every stat at MAX_LEVEL.
function StationIntro.lent(k: number): StationRules.Owned?
	local a = StationIntro.TEAM[k]
	if a == nil then
		return nil
	end
	local trained = {} :: any
	for _, stat in StationConfig.STATS do
		trained[stat] = StationConfig.STAR_FROM -- level 70, no stars: the intro was tuned for it
	end
	return { s = a.s, v = a.v, stats = StationRules.versionStats(a.s, a.v) :: StationConfig.Stats, trained = trained }
end

-- Whether legend `k` may stand in for the player's fighter `replaces` (an animal id) at `wave`: (ok, code).
function StationIntro.canLend(p: Profile, k: number, replaces: number, wave: number, now: number): (boolean, string?)
	local legend = StationIntro.lent(k)
	if legend == nil then
		return false, "loan"
	elseif StationIntro.loanFor(p, wave, now) == nil then
		return false, "loan_used"
	end
	for _, a in StationProgress.fighters(p) do
		if a.id == replaces then
			local titan = StationRules.role(legend) == StationConfig.TITAN
			if titan ~= (StationRules.role(a) == StationConfig.TITAN) then
				return false, "loan_titan"
			end
			return true, nil
		end
	end
	return false, "loan_slot"
end

-- The loan is used (when its wave starts): the boss's is done, the day is today's, the legend is met.
function StationIntro.useLoan(
	p: Profile,
	k: number,
	replaces: number,
	wave: number,
	now: number
): (Profile, boolean, string?)
	local ok, code = StationIntro.canLend(p, k, replaces, wave, now)
	if not ok then
		return p, false, code
	end
	p.loan = { boss = true, day = StationIntro.today(now) }
	local a = StationIntro.TEAM[k]
	return StationProgress.meet(p, a.s, a.v), true, nil
end

local function rank(a: StationRules.Owned): number
	return table.find(StationConfig.RARITIES, StationRules.rarity(a)) or 0
end

-- Three rolls of the starter egg. When none of the three is AT_LEAST or rarer, the last is rolled again until it is
-- (about one roll in four is).
local function rolled(rng: Rng.State): ({ StationRules.Owned }, Rng.State)
	local out: { StationRules.Owned } = {}
	local best = 0
	for k = 1, StationIntro.EGGS do
		local a
		a, rng = StationRules.hatchFrom(StationConfig.STARTER_EGG, rng)
		out[k] = a :: StationRules.Owned
		best = math.max(best, rank(out[k]))
	end
	local need = table.find(StationConfig.RARITIES, StationIntro.AT_LEAST) :: number
	for _ = 1, 1000 do -- (a cap only so a changed table can never hang the server; the spec checks it)
		if best >= need then
			break
		end
		local a
		a, rng = StationRules.hatchFrom(StationConfig.STARTER_EGG, rng)
		out[StationIntro.EGGS] = a :: StationRules.Owned
		best = rank(out[StationIntro.EGGS])
	end
	return out, rng
end

-- The animals inside the starter eggs, rolled with `rng` (the server's): the three are rolled again until they are
-- one Attack, one Defence and one Utility animal, so each of the nine starter cards has an animal to play it (QA
-- sweep, CMP-1: 81 new players in 100 missed a class, 14 had three of one). So no starter egg holds a Titan.
function StationIntro.starters(rng: Rng.State): ({ StationRules.Owned }, Rng.State)
	local out: { StationRules.Owned } = {}
	for _ = 1, 1000 do -- (a cap only so a changed table can never hang the server; the spec checks it)
		out, rng = rolled(rng)
		local has: { [string]: boolean } = {}
		for _, a in out do
			has[StationRules.role(a)] = true
		end
		if has.attack and has.defense and has.utility then
			break
		end
	end
	return out, rng
end

-- The starter egg the walk leads to, its place in `p.eggs`; nil when none can be opened (all hatched, none in a
-- nest, or the barn is full): the walk is then passed over, never waited on.
function StationIntro.starterEgg(p: Profile): number?
	if #p.animals >= math.min(StationProgress.value(p, "barn"), StationProgress.MAX_ANIMALS) then
		return nil
	end
	for k, e in p.eggs do
		if e.quick and e.since then
			return k
		end
	end
	return nil
end

-- The tutorial of a first-time player (decision 0170) is the battles, then the walk to the eggs ("eggs"), then the
-- ranch tour ("ranch"). Which of them `p` is at: where a new session starts it again. nil: finished (a save that
-- finished or skipped the intro before there was a tour is finished too).
function StationIntro.step(p: Profile): string?
	if not p.intro then
		return "battles"
	elseif not p.tour then
		return nil
	end
	return if StationIntro.starterEgg(p) then "eggs" else "ranch"
end

-- The ranch tour's cards, in order: it ends on the War Map's first region.
StationIntro.TOUR = { "nests", "train", "upgrade", "goals", "map", "region" }

-- Only a player who has finished may skip or leave: what is left to them is a replay.
function StationIntro.mayLeave(p: Profile): boolean
	return StationIntro.step(p) == nil
end

-- The tour is over. Refused before the battles are won, and while a starter egg can still be opened.
function StationIntro.endTour(p: Profile): (Profile, boolean, string?)
	local at = StationIntro.step(p)
	if at == "battles" or at == "eggs" then
		return p, false, "tour"
	end
	p.tour = false
	return p, true, nil
end

-- A battle that cannot start must not hold a first-time player: once it has been refused (`code`) for GIVE_UP
-- seconds, counted from `since`, the next refusal passes it over (it counts as won). Not for a player in a wave
-- run, whose refusal is their own doing.
StationIntro.GIVE_UP = 30
function StationIntro.passOver(code: string?, since: number?, now: number): boolean
	return since ~= nil and now - since >= StationIntro.GIVE_UP and code ~= "in_run"
end

-- The battles end for `p` at `now`: they are marked done, the tour is due, and the starter eggs, holding `animals`
-- (StationIntro.starters), go into the nests, hatching (into the storage when the nests are taken; dropped only
-- when that is full too). With them come the nine starter cards (decision 0167 F).
function StationIntro.finish(p: Profile, now: number, animals: { StationRules.Owned }): (Profile, boolean, string?)
	if p.intro then
		return p, false, "intro_done"
	end
	p.intro, p.tour = true, true
	p.coins += StationIntro.COINS
	StationProgress.addCards(p, StationProgress.STARTER_CARDS)
	p.eggs = table.clone(p.eggs)
	local nests = StationProgress.value(p, "hatchery") - StationProgress.hatching(p)
	local room = StationProgress.value(p, "hatchery") + StationProgress.value(p, "cellar") - #p.eggs
	for _, animal in animals do
		if room > 0 then
			table.insert(p.eggs, {
				egg = StationIntro.EGG,
				since = if nests > 0 then now else nil,
				animal = animal,
				quick = true,
			})
			nests -= 1
			room -= 1
		end
	end
	return p, true, nil
end

return StationIntro
