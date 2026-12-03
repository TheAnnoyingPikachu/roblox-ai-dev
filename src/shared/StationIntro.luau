--!strict
-- The intro (decisions 0116 and 0158): a new player's first fights are three battles with the Professor's team on
-- loan, on the real field, that cannot be lost; each teaches part of the controls. Then the legends go home and the
-- Professor gives three starter eggs that hatch at once, any animal at all (decision 0154). Pure rules, no Roblox
-- APIs: who is lent, which battles, what each one's setup is, and what finishing (or skipping) gives. The save only
-- records that it is done.

local BattleRules = require("./BattleRules")
local LevelRules = require("./LevelRules")
local Rng = require("./Rng")
local StationConfig = require("./StationConfig")
local StationProgress = require("./StationProgress")
local StationRules = require("./StationRules")

local StationIntro = {}

type Profile = StationProgress.Profile

-- One of each class, and the Titan. The Sphinx Jackal and the Gemshell Tortoise are out of every egg now and only
-- the Professor still has them (SHANNON, 2026-12-03: "keep them in the professors team"; StationConfig.RETIRED).
StationIntro.TEAM = {
	{ s = "jackal", v = "sphinx_jackal" },
	{ s = "tortoise", v = "gemshell_tortoise" },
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

-- The animals inside the starter eggs, rolled with `rng` (the server's). When none of the three is AT_LEAST or
-- rarer, the last is rolled again until it is (about one roll in four is).
function StationIntro.starters(rng: Rng.State): ({ StationRules.Owned }, Rng.State)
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

-- The intro ends for `p` at `now` (won, or skipped): it is marked done and the starter eggs, holding `animals`
-- (StationIntro.starters), go into the nests, hatching (into the storage when the nests are taken; dropped only
-- when that is full too).
function StationIntro.finish(p: Profile, now: number, animals: { StationRules.Owned }): (Profile, boolean, string?)
	if p.intro then
		return p, false, "intro_done"
	end
	p.intro = true
	p.coins += StationIntro.COINS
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
