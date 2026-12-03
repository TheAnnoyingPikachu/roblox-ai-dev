--!strict
local T = require("./framework")
local StationConfig = require("../src/shared/StationConfig")
local StationGoals = require("../src/shared/StationGoals")
local StationProgress = require("../src/shared/StationProgress")
local StationRewards = require("../src/shared/StationRewards")
local StationRules = require("../src/shared/StationRules")

local describe, it, expect = T.describe, T.it, T.expect

local function fresh(): StationProgress.Profile
	return StationProgress.defaults(0)
end

local function animalsFor(items: StationRewards.Items): { StationRules.Owned }
	local out = {}
	for _ in items.eggs do
		table.insert(out, { s = "jackal", stats = StationRules.versionStats("jackal", nil) :: StationConfig.Stats })
	end
	return out
end

-- Pay every goal `p` has reached, as the server does, and return how many that was.
local function settle(p: StationProgress.Profile): number
	local n = 0
	while true do
		local goal = StationGoals.due(p)
		if goal == nil then
			return n
		end
		local items = StationGoals.items(p, goal)
		local _, ok = StationGoals.finish(p, goal.id, items, animalsFor(items), 0)
		assert(ok, goal.id)
		n += 1
	end
end

describe("StationGoals teaching goals and level rewards (decision 0123)", function()
	it("weaves a teaching goal in after its stage's boss", function()
		local ids = {}
		for k, goal in StationGoals.LIST do
			ids[goal.id] = k
		end
		expect(ids.barn).toBe(ids.boss10 + 1)
		expect(ids.mill).toBe(ids.boss10 + 2)
		expect(ids.titan).toBe(ids.boss20 + 1)
		expect(ids.coat).toBe(ids.boss30 + 1)
		expect(ids.fuse).toBe(ids.boss50 + 1)
	end)

	it("pays a reward every 5 player levels to 100, the best egg on every tenth, each once", function()
		expect(#StationGoals.LEVELS).toBe(20)
		local p = fresh()
		expect(StationGoals.levelDue(p)).toBeNil()
		p.xp = StationProgress.xpFor(12)
		local goal = StationGoals.levelDue(p) :: StationGoals.Goal
		expect(goal.id).toBe("lvl5")
		local items = StationGoals.items(p, goal)
		expect(items.samples).toBe(2)
		local _, ok = StationGoals.finish(p, goal.id, items, animalsFor(items), 0)
		expect(ok).toBe(true)
		goal = StationGoals.levelDue(p) :: StationGoals.Goal
		expect(goal.id).toBe("lvl10")
		expect(StationGoals.items(p, goal).eggs[1]).toBe((StationRewards.bestEgg(p)))
		local _, again = StationGoals.finish(p, "lvl5", items, animalsFor(items), 0)
		expect(again).toBe(false) -- paid once
	end)
end)

describe("StationGoals", function()
	it("starts a new save on hatching a team, and counts its animals", function()
		local p = fresh()
		local goal = StationGoals.next(p) :: StationGoals.Goal
		expect(goal.id).toBe("team")
		expect(StationGoals.label(p, goal)).toBe("0 of 3")
		expect(StationGoals.due(p)).toBe(nil)
		for _ = 1, 2 do
			StationProgress.give(p, "jackal", nil, 1)
		end
		expect(StationGoals.label(p, goal)).toBe("2 of 3")
		expect(StationGoals.due(p)).toBe(nil)
	end)

	it("pays a reached goal once, in order, and moves on", function()
		local p = fresh()
		for _ = 1, 3 do
			StationProgress.give(p, "jackal", nil, 1)
		end
		local goal = StationGoals.due(p) :: StationGoals.Goal
		expect(goal.id).toBe("team")
		local items = StationGoals.items(p, goal)
		expect(items.coins).toBe(2 * StationRewards.wavePay(p))
		local coins = p.coins
		local _, late = StationGoals.finish(p, "wave3", items, {}, 0) -- not the goal it is on
		expect(late).toBe(false)
		local _, ok = StationGoals.finish(p, "team", items, {}, 0)
		expect(ok).toBe(true)
		expect(p.coins).toBe(coins + items.coins)
		local _, again = StationGoals.finish(p, "team", items, {}, 0)
		expect(again).toBe(false)
		expect(p.coins).toBe(coins + items.coins)
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("egg")
	end)

	it("teaches the first steps in order: buy and hatch an egg, upgrade a building, wave 3, then train", function()
		local p = fresh()
		for _ = 1, 3 do
			StationProgress.give(p, "jackal", nil, 1)
		end
		table.insert(p.eggs, { egg = "meadow", since = 0, quick = true, animal = p.animals[1] }) -- a starter egg
		expect(settle(p)).toBe(1) -- the team
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("egg")
		p.coins = 1000
		local animal = { s = "meerkat", stats = StationRules.versionStats("meerkat", nil) :: StationConfig.Stats }
		local ok
		p, ok = StationProgress.buy(p, "meadow", animal)
		assert(ok, "buy")
		expect(settle(p)).toBe(0) -- bought, waiting in the cellar
		p, ok = StationProgress.start(p, #p.eggs, 0)
		assert(ok, "start")
		expect(settle(p)).toBe(1) -- hatching
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("build")
		p, ok = StationProgress.upgrade(p, "cellar", 0) -- any building
		assert(ok, "upgrade")
		expect(settle(p)).toBe(1)
		-- the first waves with the whole team: training comes after them (decision 0158)
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("wave3")
		p.best = 3
		expect(settle(p)).toBe(1)
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("train")
		p = StationProgress.train(p, p.animals[1].id, "track", 0)
		expect(settle(p)).toBe(1)
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("gift")
	end)

	it("skips the first steps for a save that had cleared wave 3 before they came", function()
		local p = fresh()
		p.goals = { "team", "wave3" }
		local by = {}
		for _, goal in StationGoals.LIST do
			by[goal.id] = goal
		end
		expect(StationGoals.done(p, by.egg)).toBe(true)
		expect(StationGoals.done(p, by.build)).toBe(true)
		expect(StationGoals.done(p, by.train)).toBe(false)
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("train")
	end)

	it("does not finish a goal that is not reached", function()
		local p = fresh()
		local goal = StationGoals.next(p) :: StationGoals.Goal
		local _, ok = StationGoals.finish(p, goal.id, StationGoals.items(p, goal), {}, 0)
		expect(ok).toBe(false)
		expect(#p.goals).toBe(0)
	end)

	it("pays sending an animal to train with a Golden Egg, into the egg storage", function()
		local p = fresh()
		p.goals = { "team", "wave3" }
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("train")
		StationProgress.give(p, "jackal", nil, 2)
		expect(StationGoals.due(p)).toBe(nil) -- its levels are not training
		p = StationProgress.train(p, p.animals[1].id, "track", 0)
		local goal = StationGoals.due(p) :: StationGoals.Goal
		local items = StationGoals.items(p, goal)
		expect(items.eggs[1]).toBe("golden")
		local _, ok = StationGoals.finish(p, goal.id, items, animalsFor(items), 0)
		expect(ok).toBe(true)
		expect(p.eggs[1].egg).toBe("golden")
	end)

	it("makes every stage's boss a goal, counted in that stage's waves", function()
		local p = fresh()
		p.goals = { "team", "wave3", "train", "gift", "boss10", "barn", "mill", "boss20", "titan" }
		p.best = 27
		local goal = StationGoals.next(p) :: StationGoals.Goal
		expect(goal.id).toBe("boss30")
		local done, of = StationGoals.progress(p, goal)
		expect(done).toBe(7)
		expect(of).toBe(10)
		expect(StationGoals.label(p, goal)).toBe("wave 27 of 30")
		p.best = 30
		expect((StationGoals.due(p) :: StationGoals.Goal).id).toBe("boss30")
		p.best = 12 -- behind the stage: never under nothing
		expect(StationGoals.label(p, goal)).toBe("wave 20 of 30")
	end)

	it(
		"pays the first boss a Safari Egg, the second a Titan, every fifth the best egg, the others coins and samples",
		function()
			local p = fresh()
			local by = {}
			for _, goal in StationGoals.LIST do
				by[goal.id] = goal
			end
			expect(StationGoals.items(p, by.boss10).eggs[1]).toBe("safari")
			expect(StationGoals.items(p, by.boss50).eggs[1]).toBe((StationRewards.bestEgg(p)))
			local titan = StationGoals.items(p, by.boss20)
			expect(titan.animal).toBe("elephant")
			expect(#titan.eggs).toBe(0)
			local items = StationGoals.items(p, by.boss40)
			expect(items.coins).toBe(6 * StationRewards.wavePay(p))
			expect(items.samples).toBe(8)
			expect(#items.eggs).toBe(0)
		end
	)

	it("catches a returning save up, one goal after another", function()
		local p = fresh()
		for _ = 1, 4 do
			StationProgress.give(p, "jackal", nil, 3)
		end
		p.best = 27
		p.rewards.spinDay = 20000
		p = StationProgress.train(p, p.animals[4].id, "track", 0)
		expect(settle(p)).toBe(2) -- team, egg (four animals); then a building waits for an upgrade
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("build")
		expect(settle(p)).toBe(0)
		p.upgrades.barn, p.upgrades.windmill = 1, 1
		-- build, wave3, train, gift, boss10, barn, mill, boss20 (its Titan in the empty slot), titan
		expect(settle(p)).toBe(9)
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("boss30")
	end)

	it("has ids a save can keep, and ends when every goal is done", function()
		local seen = {}
		local p = fresh()
		for _, goal in StationGoals.LIST do
			expect(#goal.id <= 16).toBe(true)
			expect(seen[goal.id]).toBe(nil)
			seen[goal.id] = true
			table.insert(p.goals, goal.id)
		end
		expect(#StationGoals.LIST <= StationProgress.MAX_GOALS).toBe(true)
		expect(StationGoals.next(p)).toBe(nil)
		expect(StationGoals.due(p)).toBe(nil)
		expect(#StationProgress.sanitize(p, 0).goals).toBe(#StationGoals.LIST)
	end)

	it("keeps only short, different ids when a save is read", function()
		local p = StationProgress.sanitize({ goals = { "team", "team", 7, string.rep("x", 17), "wave3" } }, 0)
		expect(#p.goals).toBe(2)
		expect(p.goals[2]).toBe("wave3")
		expect(#StationProgress.sanitize({ goals = "team" }, 0).goals).toBe(0)
	end)
end)
