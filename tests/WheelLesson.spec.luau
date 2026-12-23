--!strict
-- WheelLesson (decision 0199, P13): the intro's scripted fight, which cannot be lost: the rules' `lesson` option keeps every
-- animal standing, the fight is the same one for the judge and the client's mirror, it always lets the Legion take a turn
-- against a perfect player (so the parry is met) and every step it teaches comes up.
local T = require("./framework")
local W = require("../src/shared/WheelDuelRules")
local StationIntro = require("../src/shared/StationIntro")
local WheelJudge = require("../src/shared/WheelJudge")
local WheelLesson = require("../src/shared/WheelLesson")
local WheelRun = require("../src/shared/WheelRun")
local WheelShow = require("../src/shared/WheelShow")

local describe, it, expect = T.describe, T.it, T.expect

local function dice(seed: number): () -> number
	local x = seed * 7919 + 1
	return function()
		x = (x * 48271) % 2147483647
		return x / 2147483647
	end
end

local TEAM = StationIntro.team() -- the Professor's four, the Titan last
local TITAN = #TEAM

local function level(): WheelRun.Level
	return WheelLesson.level(TEAM, TITAN)
end

-- The policies a person might play as, from perfect to one that lands nothing.
local POLICIES = {
	{ hit = 1, aim = 1 },
	{ hit = 0.7, aim = 0.7 },
	{ hit = 0.3, aim = 0.2 },
	{ hit = 0, aim = 0 },
}

-- A fight to its end by `policy` with `opts` (the lesson's own, by default). `look` sees the rules after every input.
local function fight(seed: number, policy: any, opts: W.Options?, look: ((rules: any) -> ())?): any
	local lv = level()
	local rules: any = W.new(lv.fighters, seed, opts or lv.opts)
	assert(rules, "the lesson's fight makes a run")
	local rnd = dice(seed)
	if look then
		look(rules) -- (the opening: the first phase is on the screen before any input)
	end
	for _ = 1, 20000 do
		if rules.phase == "over" then
			return rules
		end
		assert(W.apply(rules, WheelShow.bot(rules, policy, rnd)), "the bot's input was refused")
		if look then
			look(rules)
		end
	end
	error("a lesson fight went on past 20000 inputs")
end

describe("WheelLesson the fight and its rules option", function()
	it("is a fight the rules take for a team of one to four, with and without the Titan", function()
		for size = 1, 4 do
			local team, titan = {}, nil
			for i = 1, size do
				table.insert(team, TEAM[i])
			end
			if size == 4 then
				titan = size
			end
			local lv = WheelLesson.level(team, titan)
			expect(#lv.fighters).toBe(size)
			expect(lv.opts.lesson).toBe(true)
			expect(#lv.fight.foes).toBe(3)
			expect(W.new(lv.fighters, 5, lv.opts) ~= nil).toBe(true)
		end
	end)

	it("makes the same fight each time: three Shadow Knights on reels with no Skull", function()
		local a, b = WheelLesson.fight(), WheelLesson.fight()
		expect(#a.foes).toBe(3)
		for i, foe in a.foes do
			expect(foe.id).toBe("shadow_knight")
			expect(foe.hp).toBe(WheelLesson.HP)
			expect(foe.hp).toBe(b.foes[i].hp)
			expect(foe.boss).toBeNil()
		end
		for _, id in a.top do
			expect(id ~= "skull").toBe(true)
		end
		for _, id in a.bot do
			expect(id ~= "skull").toBe(true)
		end
		a.top[1], a.foes[1].hp = "changed", 1 -- (a copy each time: one that is changed changes no other)
		expect(WheelLesson.fight().top[1]).toBe(WheelLesson.TOP[1])
		expect(WheelLesson.fight().foes[1].hp).toBe(WheelLesson.HP)
	end)

	it("takes the lesson option as a boolean only", function()
		local lv = level()
		for _, bad in { "yes", 1, {} } :: { any } do
			local opts: any = { fights = lv.opts.fights, lesson = bad }
			local run, why = W.new(lv.fighters, 1, opts)
			expect(run).toBeNil()
			expect(why).toBe("options")
		end
		expect(W.new(lv.fighters, 1, { fights = lv.opts.fights, lesson = false }) ~= nil).toBe(true)
	end)

	it("makes the animal at the Titan's place an attacker, as the campaign's levels do", function()
		local team = { TEAM[1], TEAM[2] } -- (a jackal and a tortoise: no Titan among them)
		expect(WheelLesson.level(team, 2).fighters[2].class).toBe("attack")
		expect(WheelLesson.level(team, nil).fighters[2].class).toBe("defense")
	end)

	it("is plain, whole and the same for everyone: no reel cards, every animal on its full health", function()
		local lv = level()
		for _, f in lv.fighters do
			expect(f.bot).toBeNil()
			expect(f.have).toBeNil()
		end
		expect(lv.stage).toBe(1)
		expect(lv.level).toBe(1)
	end)
end)

describe("WheelLesson it cannot be lost", function()
	it("keeps every animal standing at 1 health or more, whatever is pressed, and ends in a win", function()
		for _, policy in POLICIES do
			for seed = 1, 60 do
				local rules = fight(seed, policy, nil, function(r)
					for _, u in r.me do
						assert(u.hp >= 1 and not u.down, "an animal fell in the lesson")
					end
				end)
				expect(WheelLesson.verdict(rules)).toBe("won")
				expect(rules.stats.fell).toBe(0)
			end
		end
	end)

	it(
		"is the option that does it: the same fight with the Legion hitting hard and no lesson loses, with it does not",
		function()
			local lv = level()
			local hard: W.Options = { fights = lv.opts.fights, foeDmg = 80 }
			local plainLost, lessonLost, fell = 0, 0, 0
			for seed = 1, 30 do
				local plain = fight(seed, { hit = 0, aim = 0 }, hard)
				if plain.result == "lost" then
					plainLost += 1
				end
				local kept = fight(seed, { hit = 0, aim = 0 }, { fights = lv.opts.fights, foeDmg = 80, lesson = true })
				if kept.result ~= "won" then
					lessonLost += 1
				end
				fell += kept.stats.fell
			end
			expect(plainLost > 0).toBe(true)
			expect(lessonLost).toBe(0)
			expect(fell).toBe(0)
		end
	)

	it("has no round cap and never says lost: only a win ends it", function()
		local rules: any = W.new(level().fighters, 3, level().opts)
		expect(WheelLesson.verdict(rules)).toBeNil()
		rules.round = WheelRun.ROUND_CAP + 5 -- (past the campaign's cap)
		expect(WheelLesson.verdict(rules)).toBeNil()
		expect(WheelRun.verdict(rules)).toBe("lost")
		rules.phase, rules.result = "over", "won"
		expect(WheelLesson.verdict(rules)).toBe("won")
	end)

	it("is won within the campaign's own round cap by anyone who lands a third of the beats", function()
		for seed = 1, 60 do
			for _, policy in { POLICIES[1], POLICIES[2] } do
				expect(fight(seed, policy).round <= WheelRun.ROUND_CAP).toBe(true)
			end
		end
		local slow = 0
		for seed = 1, 60 do
			if fight(seed, POLICIES[3]).round > WheelRun.ROUND_CAP then
				slow += 1
			end
		end
		expect(slow).toBe(0)
	end)

	it("lets the Legion take a turn against a perfect player, so the parry is always met", function()
		for seed = 1, 60 do
			local parried = false
			local rules = fight(seed, POLICIES[1], nil, function(r)
				parried = parried or r.phase == "parry"
			end)
			expect(rules.round >= 2).toBe(true)
			expect(parried).toBe(true)
		end
	end)
end)

describe("WheelLesson what it teaches", function()
	it("shows each step once, the first time its phase comes, and nothing for a phase that teaches nothing", function()
		local seen: { [string]: boolean } = {}
		local order = {}
		for _, s in WheelLesson.STEPS do
			expect(WheelLesson.step(s.phase, seen)).toBe(s.id)
			expect(WheelLesson.step(s.phase, seen)).toBe(s.id) -- (asking does not mark it: the screen does)
			seen[s.id] = true
			expect(WheelLesson.step(s.phase, seen)).toBeNil()
			table.insert(order, s.id)
		end
		expect(WheelLesson.step("over", {})).toBeNil()
		expect(WheelLesson.step("pick", {})).toBeNil()
		expect(WheelLesson.step("", {})).toBeNil()
		expect(#order).toBe(#WheelLesson.STEPS)
	end)

	it("teaches these seven, in this order (the screens read them)", function()
		local ids, phases = {}, {}
		for _, s in WheelLesson.STEPS do
			table.insert(ids, s.id)
			table.insert(phases, s.phase)
		end
		expect(table.concat(ids, ",")).toBe("reels,lock,order,aim,qte,parry,special")
		expect(table.concat(phases, ",")).toBe("spin,landed,order,aim,qte,parry,choose")
	end)

	it("has a step for a phase of the rules only, each once", function()
		local phases, ids = {}, {}
		for _, s in WheelLesson.STEPS do
			expect(phases[s.phase]).toBeNil()
			expect(ids[s.id]).toBeNil()
			phases[s.phase], ids[s.id] = true, true
		end
		-- (every one is a phase the rules' header names)
		for phase in phases do
			expect(
				table.find({ "choose", "spin", "landed", "order", "aim", "qte", "parry", "pick", "over" }, phase) ~= nil
			).toBe(true)
		end
	end)

	-- Which steps a fight shows: each step the first time its phase comes, once.
	local function shownIn(seed: number, policy: any): { string }
		local seen: { [string]: boolean } = {}
		local shown = {}
		fight(seed, policy, nil, function(r)
			local id = WheelLesson.step(r.phase, seen)
			if id then
				seen[id] = true
				table.insert(shown, id)
			end
		end)
		return shown
	end

	it("shows every step but the special in every fight of a player who lands a third of the beats or more", function()
		for seed = 1, 40 do
			for _, policy in { POLICIES[1], POLICIES[2], POLICIES[3] } do
				local shown = shownIn(seed, policy)
				for _, s in WheelLesson.STEPS do
					if s.id ~= "special" then
						expect(table.find(shown, s.id) ~= nil).toBe(true)
					end
				end
				expect(shown[1]).toBe("reels") -- (the first thing taught is the reels)
			end
		end
	end)

	it("shows the special too to a perfect player, whose bar fills, and never twice", function()
		for seed = 1, 40 do
			local shown = shownIn(seed, POLICIES[1])
			expect(#shown).toBe(#WheelLesson.STEPS)
			expect(table.find(shown, "special") ~= nil).toBe(true)
		end
	end)
end)

describe("WheelLesson the judge and the client's mirror", function()
	it("sends the lesson with the sheet, so the mirror is the judge's twin", function()
		local lv = level()
		local sheet = WheelRun.sheet(lv)
		expect(sheet.lesson).toBe(true)
		expect(WheelShow.options(sheet.fight, sheet).lesson).toBe(true)
		expect(WheelShow.options(sheet.fight, nil).lesson).toBeNil()
	end)

	it("plays the same, hit for hit, in the judge's run and the mirror's, with the Legion hitting hard", function()
		for seed = 1, 20 do
			local lv = level()
			lv.opts.foeDmg = 80 -- (so that, without the option, animals fall: the twin must keep them up too)
			local judge = WheelJudge.new(lv.fighters, lv.fight, seed, 0, lv.opts) :: any
			expect(judge ~= nil).toBe(true)
			local sheet = WheelRun.sheet(lv)
			local mirror: any = W.new(sheet.fighters, seed, WheelShow.options(sheet.fight, sheet))
			local rules: any = judge.run
			local rnd = dice(seed)
			for _ = 1, 20000 do
				if rules.phase == "over" then
					break
				end
				local input = WheelShow.bot(rules, { hit = 0.3, aim = 0.3 }, rnd)
				expect((W.apply(rules, input))).toBe(true)
				expect((W.apply(mirror, input))).toBe(true)
				expect(mirror.phase).toBe(rules.phase)
				for i, u in rules.me do
					expect(mirror.me[i].hp).toBe(u.hp)
					expect(mirror.me[i].down).toBe(u.down)
					expect(u.hp >= 1).toBe(true)
				end
			end
			expect(rules.phase).toBe("over")
			expect(mirror.result).toBe("won")
		end
	end)
end)
