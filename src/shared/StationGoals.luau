--!strict
-- Animal Stations goals (decision 0115): one goal is always on screen with what it pays (the strip at the
-- top of the HUD). The goals come in a fixed order and the first one a save has not finished is "the goal":
-- the early ones teach the game, then every region's boss is one. Pure rules, no Roblox APIs: the server
-- pays a goal the moment the save shows it reached, through StationRewards (coins in wave pays, so a goal
-- is worth the same at any point of the game), and the HUD draws the strip from the same functions.

local LevelRules = require("./LevelRules")
local RumbleRules = require("./RumbleRules")
local StationProgress = require("./StationProgress")
local StationRewards = require("./StationRewards")
local StationRules = require("./StationRules")

local StationGoals = {}

type Profile = StationProgress.Profile
export type Goal = {
	id: string, -- kept in the save: 16 characters at most, never reused
	text: string,
	of: number, -- how many it takes
	from: number?, -- a boss goal counts battles from here ("battle 27 of 30")
	count: (p: Profile) -> number,
	reward: StationRewards.Spec,
	skip: ((p: Profile) -> boolean)?, -- a save this is true for never gets the goal (it was past it when it came)
	early: boolean?, -- paid as soon as it is reached, whatever goal the save is on (`due`)
}

-- an animal at a training ground (training is only written to the save when it changes, so a level gained
-- would not be seen until then; and hatched animals, the intro's starters too, start at rolled levels)
local function training(p: Profile): number
	for _, a in p.animals do
		if a.at then
			return 1
		end
	end
	return 0
end

StationGoals.BOSS_EGG_EVERY = 5 -- every fifth stage's boss pays the best egg the player has unlocked
-- The boss goals end with the campaign's regions (QA sweep, ECO-6: after region 10 the strip asked for "the wave
-- 110 boss" for ever, twenty goals nobody could reach). What the goals of stages 11 to 30 paid is folded into the
-- ten: region r's boss pays its own and those of stages r + 10 and r + 20 (`bossPay`).
StationGoals.REGIONS = #RumbleRules.STAGES
-- What stage `stage`'s boss paid when each of the 30 stages had its goal.
local function stagePay(stage: number): StationRewards.Spec
	return if stage == 1
		then { egg = "safari" } -- the first boss: a taste of the egg after the next
		elseif stage == 2 then { animal = "elephant" } -- the first Titan, guaranteed (decision 0121)
		elseif stage % StationGoals.BOSS_EGG_EVERY == 0 then { egg = "best" }
		else { pays = 6, samples = 2 * stage }
end
local function bossPay(region: number): StationRewards.Spec
	local out = stagePay(region)
	for stage = region + StationGoals.REGIONS, LevelRules.LAST // LevelRules.BOSS_EVERY, StationGoals.REGIONS do
		local more = stagePay(stage)
		out.pays = if more.pays then (out.pays or 0) + more.pays else out.pays
		out.samples = if more.samples then (out.samples or 0) + more.samples else out.samples
		out.eggs = if more.egg then (out.eggs or 1) + 1 else out.eggs -- (a fifth stage's: the best egg, as the region's)
	end
	return out
end

-- Teaching goals (decision 0123, build 4 A): woven in after a stage's boss, each shows one thing the game has
-- that the waves never ask for. By the stage they follow.
local function one(x: boolean): number
	return if x then 1 else 0
end
local TEACH: { [number]: { Goal } } = {
	[1] = {
		{
			id = "barn",
			text = "Upgrade your Barn",
			of = 1,
			count = function(p)
				return one((p.upgrades.barn or 0) >= 1)
			end,
			reward = { pays = 3 },
		},
		{
			id = "mill",
			text = "Build the Windmill",
			of = 1,
			count = function(p)
				return one((p.upgrades.windmill or 0) >= 1)
			end,
			reward = { samples = 5 },
		},
	},
	[2] = {
		{
			id = "titan",
			text = "Put a Titan in its slot",
			of = 1,
			count = function(p)
				return one(p.titan ~= nil)
			end,
			reward = { pays = 4, samples = 4 },
		},
	},
	[3] = {
		{
			id = "coat",
			text = "Own an animal with a coat",
			of = 1,
			count = function(p)
				for _, a in p.animals do
					if StationProgress.coatTier(a) >= 1 then
						return 1
					end
				end
				return 0
			end,
			reward = { pays = 5 },
		},
	},
	[5] = {
		{
			id = "fuse",
			text = "Fuse four of a coat into a better one",
			of = 1,
			count = function(p)
				for _, a in p.animals do
					if StationProgress.coatTier(a) >= 2 then
						return 1
					end
				end
				return 0
			end,
			reward = { egg = "best" },
		},
	},
}
-- The first steps (SHANNON, 2026-12-03: "making players familiar with the game, buying and hatching their first
-- egg, training their first animal and buying their first ranch upgrade"): the HUD's guide rings what to press
-- for each (HudGuide). Saves that had cleared wave 3 when they came in never get the new ones.
-- "wave3" is three battles won (QA sweep, PLAY-31, ECO-6: "Clear wave 3" stood at 0 of 3 through all of region 1,
-- where `best` moves only when the boss falls): campaign levels won (`won`), or battles cleared one by one (`best`),
-- whichever is more. Its id stays, so a save that has it keeps it.
local function pastStart(p: Profile): boolean
	return table.find(p.goals, "wave3") ~= nil
end
local list: { Goal } = {
	{
		id = "team",
		text = "Hatch a team of three",
		of = 3,
		count = function(p)
			return #p.animals
		end,
		reward = { pays = 2 },
	},
	{
		id = "egg",
		text = "Buy an egg and hatch it",
		of = 1,
		count = function(p)
			for _, e in p.eggs do
				if e.since and not e.quick then -- the starter eggs are quick
					return 1
				end
			end
			return one(#p.animals > 3)
		end,
		reward = { pays = 2 },
		skip = pastStart,
	},
	{
		id = "build",
		text = "Upgrade a ranch building",
		of = 1,
		count = function(p)
			for _, level in p.upgrades do
				if level >= 1 then
					return 1
				end
			end
			return 0
		end,
		reward = { pays = 3 },
		skip = pastStart,
	},
	{
		id = "wave3",
		text = "Win 3 battles",
		of = 3,
		count = function(p)
			return math.max(p.best, p.won)
		end,
		reward = { pays = 4 },
	},
	-- after wave 3 (decision 0158): sending one of three to train left two for the first waves, and the sweep of the
	-- first 15 minutes lost wave 2 so
	{ id = "train", text = "Send an animal to train", of = 1, count = training, reward = { egg = "golden" } }, -- decision 0135: was a Wild Egg
	{
		id = "gift",
		text = "Open one of today's gifts",
		of = 1,
		count = function(p)
			return p.rewards.weekGot + #p.rewards.monthGot + (if p.rewards.spinDay > 0 then 1 else 0)
		end,
		reward = { samples = 3 },
	},
}
for stage = 1, StationGoals.REGIONS do
	local wave = stage * LevelRules.BOSS_EVERY
	local from = wave - LevelRules.BOSS_EVERY
	table.insert(list, {
		id = `boss{wave}`, -- (the ids of the wave goals they were: a save that has "boss10" keeps it)
		text = `Beat the Region {stage} boss`,
		of = LevelRules.BOSS_EVERY,
		from = from,
		count = function(p)
			return p.best - from
		end,
		reward = bossPay(stage),
		-- the first Titan must not wait behind the goals before it (QA sweep, ECO-18: region 3 needs a Titan)
		early = if stage == 2 then true else nil,
	})
	for _, goal in TEACH[stage] or {} do
		table.insert(list, goal)
	end
end
StationGoals.LIST = list

-- A reward every LEVEL_EVERY player levels up to LEVEL_TOP (decision 0123, build 4 A): wave pays and samples,
-- the best egg on every tenth. Kept in the save's goals list as "lvl5", "lvl10"..., paid as soon as reached.
StationGoals.LEVEL_EVERY, StationGoals.LEVEL_TOP = 5, 100
local levels: { Goal } = {}
for level = StationGoals.LEVEL_EVERY, StationGoals.LEVEL_TOP, StationGoals.LEVEL_EVERY do
	table.insert(levels, {
		id = `lvl{level}`,
		text = `Reach player level {level}`,
		of = level,
		count = function(p)
			return StationProgress.playerLevel(p)
		end,
		reward = if level % 10 == 0 then { egg = "best" } else { pays = 4, samples = level // 5 * 2 },
	})
end
StationGoals.LEVELS = levels

-- The level reward `p` has reached and not been paid, the lowest first; nil when none.
function StationGoals.levelDue(p: Profile): Goal?
	for _, goal in levels do
		if table.find(p.goals, goal.id) == nil and goal.count(p) >= goal.of then
			return goal
		end
	end
	return nil
end

-- Whether `p` is through `goal`: done, or skipped.
function StationGoals.done(p: Profile, goal: Goal): boolean
	return table.find(p.goals, goal.id) ~= nil or (goal.skip ~= nil and goal.skip(p))
end

-- The goal `p` is on: the first it is not through (nil once every goal is done).
function StationGoals.next(p: Profile): Goal?
	for _, goal in list do
		if not StationGoals.done(p, goal) then
			return goal
		end
	end
	return nil
end

-- How far `p` is on `goal`: done so far (never more than it takes) and how many it takes.
function StationGoals.progress(p: Profile, goal: Goal): (number, number)
	return math.clamp(goal.count(p), 0, goal.of), goal.of
end

-- The strip's small print: "2 of 3", or "battle 27 of 30" for a boss.
function StationGoals.label(p: Profile, goal: Goal): string
	local done, of = StationGoals.progress(p, goal)
	return if goal.from then `battle {goal.from + done} of {goal.from + of}` else `{done} of {of}`
end

-- The goal `p` is on, if it has reached it: the server pays it now. Failing that, an `early` goal it has reached
-- (QA sweep, ECO-18): the strip stays on the goal the save is on, and passes the early one when it comes to it.
function StationGoals.due(p: Profile): Goal?
	local goal = StationGoals.next(p)
	if goal and goal.count(p) >= goal.of then
		return goal
	end
	for _, g in list do
		if g.early and not StationGoals.done(p, g) and g.count(p) >= g.of then
			return g
		end
	end
	return nil
end

-- What `goal` pays `p` right now.
function StationGoals.items(p: Profile, goal: Goal): StationRewards.Items
	return StationRewards.resolve(p, goal.reward)
end

-- Finish the goal `id`: it must be the one `p` is on and reached. `items` is what it pays (`items`, worked
-- out before the change) and `animals` the animals inside its eggs, so the change can run twice.
function StationGoals.finish(
	p: Profile,
	id: string,
	items: StationRewards.Items,
	animals: { StationRules.Owned },
	now: number
): (Profile, boolean, string?)
	local goal = StationGoals.due(p)
	if goal == nil or goal.id ~= id then
		goal = StationGoals.levelDue(p) -- or a level reward
	end
	if goal == nil or goal.id ~= id then
		return p, false, "goal"
	end
	local _, ok, code = StationRewards.grant(p, items, animals, nil, now)
	if not ok then
		return p, false, code
	end
	table.insert(p.goals, id)
	return p, true, nil
end

return StationGoals
