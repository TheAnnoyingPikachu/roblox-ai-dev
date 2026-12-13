--!strict
local T = require("./framework")
local LevelRules = require("../src/shared/LevelRules")
local RumbleCampaign = require("../src/shared/RumbleCampaign")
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

	it("pays a reward every 5 player levels to 100, the egg below the best on every tenth, each once", function()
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
		p.best = 20 -- the Dusk Egg is open: the reward is the Safari Egg (QA sweep, ECO-4)
		expect(table.concat(StationGoals.items(p, goal).eggs, " ")).toBe("safari")
		expect(StationGoals.items(p, goal).eggs[1]).toBe((select(2, StationRewards.bestEgg(p))))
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
		local wave3 = StationGoals.next(p) :: StationGoals.Goal
		expect(`{wave3.id}: {wave3.text}`).toBe("wave3: Win 3 battles")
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

	it("counts won campaign levels towards Win 3 battles, banked that day or not (QA sweep, PLAY-31)", function()
		local p = fresh()
		StationProgress.give(p, "jackal", nil, 1)
		p.team = { p.animals[1].id }
		p.goals = { "team", "egg", "build" }
		local goal = StationGoals.next(p) :: StationGoals.Goal
		expect(StationGoals.label(p, goal)).toBe("0 of 3")
		RumbleCampaign.bank(p, 1, 1, 20000)
		expect(`{p.best} {StationGoals.label(p, goal)}`).toBe("0 1 of 3") -- the best battle has not moved: the goal has
		RumbleCampaign.bank(p, 1, 1, 20000) -- the same level again that day: nothing banked, a battle won all the same
		expect(StationGoals.label(p, goal)).toBe("2 of 3")
		expect(StationGoals.due(p)).toBe(nil)
		p = StationProgress.sanitize(p, 0) -- the count is in the save
		RumbleCampaign.bank(p, 1, 2, 20001)
		expect((StationGoals.due(p) :: StationGoals.Goal).id).toBe("wave3")
		-- a save from before the count, two waves cleared one by one: where it was
		local old = StationProgress.sanitize({ best = 2, goals = { "team", "egg", "build" } }, 0)
		expect(`{old.won} {StationGoals.label(old, goal)}`).toBe("0 2 of 3")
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

	it("makes every region's boss a goal, counted in that region's battles", function()
		local p = fresh()
		p.goals = { "team", "wave3", "train", "gift", "boss10", "barn", "mill", "boss20", "titan" }
		p.best = 27
		local goal = StationGoals.next(p) :: StationGoals.Goal
		expect(goal.id).toBe("boss30")
		local done, of = StationGoals.progress(p, goal)
		expect(done).toBe(7)
		expect(of).toBe(10)
		expect(goal.text).toBe("Beat the Region 3 boss")
		expect(StationGoals.label(p, goal)).toBe("battle 27 of 30")
		p.best = 30
		expect((StationGoals.due(p) :: StationGoals.Goal).id).toBe("boss30")
		p.best = 12 -- behind the stage: never under nothing
		expect(StationGoals.label(p, goal)).toBe("battle 20 of 30")
	end)

	it(
		"ends the boss goals at the ten regions, and loads a save that holds the later ones (QA sweep, ECO-6)",
		function()
			local ids, last = {}, nil
			for _, goal in StationGoals.LIST do
				table.insert(ids, goal.id)
				last = if goal.from then goal else last
			end
			expect((last :: StationGoals.Goal).id).toBe("boss100")
			expect(table.find(ids, "boss110")).toBe(nil)
			-- a save that was on the wave 110 boss's goal, and one that had finished it: every goal is done
			for _, extra in { {}, { "boss110", "boss120" } } do
				local goals = table.clone(ids)
				table.move(extra, 1, #extra, #goals + 1, goals)
				local p = StationProgress.sanitize({ best = 115, goals = goals }, 0)
				expect(#p.goals).toBe(#ids + #extra) -- (nothing dropped: an older server would still know them)
				expect(StationGoals.next(p)).toBe(nil)
				expect(StationGoals.due(p)).toBe(nil)
			end
			-- a save part of the way: the goal it was on, with what it pays now
			local p = StationProgress.sanitize({ best = 27, goals = { "team", "wave3", "train", "gift", "boss10" } }, 0)
			expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("barn")
		end
	)

	it(
		"pays the first boss a Safari Egg, the second a Titan, the fifth and tenth the egg below the best, the others coins and samples",
		function()
			local by = {}
			for _, goal in StationGoals.LIST do
				by[goal.id] = goal
			end
			local function at(region: number): StationRewards.Items -- as it is paid: the boss has just fallen
				local p = fresh()
				p.best = region * 10
				return StationGoals.items(p, by[`boss{region * 10}`])
			end
			local first = at(1)
			expect(`{table.concat(first.eggs, " ")} {first.coins} {first.samples}`).toBe("safari 0 0")
			local titan = at(2)
			expect(`{titan.animal} {#titan.eggs} {titan.coins} {titan.samples}`).toBe("elephant 0 0 0")
			expect(table.concat(at(5).eggs, " ")).toBe("ivory") -- (the Legend Egg is the best then: batch 8)
			expect(table.concat(at(10).eggs, " ")).toBe("divine") -- (the Celestial Egg is)
			local items = at(4)
			local p = fresh()
			p.best = 40
			expect(`{items.coins} {items.samples} {#items.eggs}`).toBe(`{6 * StationRewards.wavePay(p)} 8 0`)
			-- all ten together: 36 wave pays, 74 samples, a Safari Egg and two eggs below the best. What stages 11 to
			-- 30 paid (96 pays, 640 samples, four best eggs) is cut (QA sweep, ECO-4; decision 0168, batch 6)
			local pays, samples, eggs = 0, 0, 0
			for stage = 1, 10 do
				local spec = by[`boss{stage * 10}`].reward
				pays += spec.pays or 0
				samples += spec.samples or 0
				eggs += if spec.egg == "below" then spec.eggs or 1 else 0
				expect(spec.egg ~= "best").toBe(true)
			end
			expect(`{pays} {samples} {eggs}`).toBe("36 74 2")
		end
	)

	it("pays a region's boss goal less in coins than one replay of that region (QA sweep, ECO-4)", function()
		for _, goal in StationGoals.LIST do
			local wave = tonumber(string.match(goal.id, "^boss(%d+)$"))
			if wave then
				local p = fresh()
				p.best = wave
				local replay = 0
				for n = wave - 9, wave do
					replay += LevelRules.reward(n, n)
				end
				local items = StationGoals.items(p, goal)
				-- (it paid 6 to 8 replays' worth when three stages' rewards were folded into each: 2.4 first clears)
				expect(`{goal.id} {items.coins < replay} {#items.eggs <= 1}`).toBe(`{goal.id} true true`)
			end
		end
	end)

	it("catches a returning save up, one goal after another", function()
		local p = fresh()
		for _ = 1, 4 do
			StationProgress.give(p, "jackal", nil, 3)
		end
		p.best = 27
		p.rewards.spinDay = 20000
		p = StationProgress.train(p, p.animals[4].id, "track", 0)
		-- team, egg (four animals), and the Region 2 boss's Titan out of turn; then a building waits for an upgrade
		expect(settle(p)).toBe(3)
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("build")
		expect(settle(p)).toBe(0)
		p.upgrades.barn, p.upgrades.windmill = 1, 1
		-- build, wave3, train, gift, boss10, barn, mill, then titan (the Region 2 boss's goal is passed: it is paid)
		expect(settle(p)).toBe(8)
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("boss30")
	end)

	it("gives the first Titan when the Region 2 boss falls, whatever goal the save is on (QA sweep, ECO-18)", function()
		local p = fresh()
		for _ = 1, 3 do
			StationProgress.give(p, "jackal", nil, 1)
		end
		p.goals = { "egg" }
		expect(settle(p)).toBe(1) -- team; the save now waits on "Upgrade a ranch building"
		p.best = 10
		expect(StationGoals.due(p)).toBe(nil) -- the Region 1 boss's goal still waits its turn
		p.best = 20
		local goal = StationGoals.due(p) :: StationGoals.Goal
		expect(goal.id).toBe("boss20")
		expect(StationGoals.items(p, goal).animal).toBe("elephant")
		expect(settle(p)).toBe(1)
		expect(`{p.animals[4].s} {p.titan == p.animals[4].id}`).toBe("elephant true") -- in its slot, for region 3
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("build") -- the strip has not moved
		expect(StationGoals.due(p)).toBe(nil) -- and it is paid once
		-- the goals before it, done later, pass it without paying it again
		p.goals = { "team", "egg", "build", "wave3", "train", "gift", "boss10", "barn", "mill", "boss20" }
		p.titan = nil
		expect((StationGoals.next(p) :: StationGoals.Goal).id).toBe("titan")
		expect(StationGoals.due(p)).toBe(nil)
		expect(#p.animals).toBe(4)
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
