--!strict
-- WheelMode (decision 0199, P12a): the bounty's fight with its twist and the tower's floors. The pay is the card
-- campaign's (`claim` and `climbed`, pinned by RumbleCampaign.spec), so what is held here is what the Wheel adds: the
-- fight, its sizing and twist, the climb and where it ends.
local T = require("./framework")
local RumbleCampaign = require("../src/shared/RumbleCampaign")
local RumbleData = require("../src/shared/RumbleData")
local StationProgress = require("../src/shared/StationProgress")
local W = require("../src/shared/WheelDuelRules")
local WheelCampaign = require("../src/shared/WheelCampaign")
local WheelMode = require("../src/shared/WheelMode")
local WheelRun = require("../src/shared/WheelRun")

local describe, it, expect = T.describe, T.it, T.expect

type Profile = StationProgress.Profile

-- A save with a Jackal, a Tortoise and a Meerkat in the team and `best` as its best battle.
local function player(best: number): Profile
	local p = StationProgress.defaults(0)
	for _, s in { "jackal", "tortoise", "meerkat" } do
		StationProgress.give(p, s, nil, 1)
	end
	p.best = best
	return p
end

local function teamOf(p: Profile): { any }
	return StationProgress.fighters(p)
end

-- The team with the stamina to earn the second redraw, on its second animal.
local function staminaTeam(p: Profile): { any }
	local team = teamOf(p)
	local second: any = team[2]
	second.trained = { speed = 0, strength = 0, stamina = 70, mana = 0, health = 0, defence = 0 }
	return team
end

local WON = { qtes = 10, landed = 10, fell = 0 }

-- The days of one bounty cycle (level 4 to 8 and the three twists): 0 is Iron Legion, 1 Fury, 2 Drought.
local IRON, FURY, DROUGHT = 0, 1, 2

describe("WheelMode bounty", function()
	it(
		"is the card combat's bounty: the highest region the save may start, level 4 to 8, the twist by the day",
		function()
			local p = player(25)
			for day = 0, 14 do
				local stage, bounty = WheelMode.bounty(p, day)
				expect(stage).toBe(3)
				expect(stage).toBe(RumbleCampaign.bounty(p, day).stage)
				expect(bounty.level).toBe(4 + day % 5)
				expect(bounty.twist).toBe(RumbleCampaign.TWISTS[day % 3 + 1])
			end
			expect((WheelMode.bounty(player(300), 0))).toBe(10)
		end
	)

	it("is one fight of the campaign's own level, every animal at full health", function()
		local p = player(25)
		local team = teamOf(p)
		for day = 0, 9 do
			local level, bounty = WheelMode.bountyLevel(p, day, team, nil)
			assert(level and bounty, "a team of three has a bounty")
			expect(level.stage).toBe(3)
			expect(level.level).toBe(bounty.level)
			local fights = level.opts.fights :: { W.Fight }
			expect(#fights).toBe(1)
			local base = WheelCampaign.fight(3, bounty.level) :: W.Fight
			expect(level.fight.name).toBe(base.name)
			expect(#level.fight.foes).toBe(#base.foes)
			for _, f in level.fighters do
				expect(f.have).toBe(f.hp) -- (full health: nothing carried, so nothing floored)
			end
		end
	end)

	it("makes Iron Legion half again the foes' health and nothing else", function()
		local p = player(25)
		local level, bounty = WheelMode.bountyLevel(p, IRON, teamOf(p), nil)
		assert(level and bounty, "a bounty")
		local base = WheelCampaign.options(3, bounty.level) :: W.Options
		expect(level.opts.foeHp).toBe((base.foeHp :: number) * 1.5)
		expect(level.opts.foeDmg).toBe(base.foeDmg)
		expect(level.opts.redraws).toBeNil()
	end)

	it("makes Fury forty percent harder blows and nothing else", function()
		local p = player(25)
		local level, bounty = WheelMode.bountyLevel(p, FURY, teamOf(p), nil)
		assert(level and bounty, "a bounty")
		local base = WheelCampaign.options(3, bounty.level) :: W.Options
		expect(level.opts.foeDmg).toBe((base.foeDmg :: number) * 1.4)
		expect(level.opts.foeHp).toBe(base.foeHp)
		expect(level.opts.redraws).toBeNil()
	end)

	it("makes Drought take the redraws away and nothing else", function()
		local p = player(25)
		local level, bounty = WheelMode.bountyLevel(p, DROUGHT, teamOf(p), nil)
		assert(level and bounty, "a bounty")
		local base = WheelCampaign.options(3, bounty.level) :: W.Options
		expect(level.opts.foeHp).toBe(base.foeHp)
		expect(level.opts.foeDmg).toBe(base.foeDmg)
		expect(level.opts.redraws).toBe(0)
		local run = W.new(level.fighters, 1, level.opts)
		assert(run, "the fight must make a run")
		expect(run.redraws).toBe(0)
	end)

	it("takes the stamina stat's second redraw away from a team that has it", function()
		local p = player(25)
		local team = staminaTeam(p)
		local plain = WheelRun.level(WheelRun.new(3, #team, 0) :: WheelRun.Run, team, nil) :: WheelRun.Level
		expect(plain.fighters[2].spare).toBe(true) -- (the stamina stat has earned the team a second redraw)
		local level = WheelMode.bountyLevel(p, DROUGHT, team, nil) :: WheelRun.Level
		for _, f in level.fighters do
			expect(f.spare).toBe(false) -- (whichever animal had it)
		end
		local run = W.new(level.fighters, 1, level.opts)
		assert(run, "the fight must make a run")
		expect(run.redraws).toBe(0)
	end)

	it("leaves the stamina stat's second redraw to a team on Iron Legion and Fury", function()
		local p = player(25)
		local team = staminaTeam(p)
		for _, day in { IRON, FURY } do
			local level = WheelMode.bountyLevel(p, day, team, nil) :: WheelRun.Level
			expect(level.fighters[2].spare).toBe(true)
			local run = W.new(level.fighters, 1, level.opts)
			assert(run, "the fight must make a run")
			expect(run.redraws).toBe(W.K.reel.REDRAWS + 1)
		end
	end)

	it(
		"plays: each twisted level makes a run, and Iron Legion's foes have more health than the plain level's",
		function()
			local p = player(25)
			local team = teamOf(p)
			for day = 0, 2 do
				local level = WheelMode.bountyLevel(p, day, team, nil) :: WheelRun.Level
				expect((W.new(level.fighters, 7, level.opts))).toBeTruthy()
			end
			local iron = WheelMode.bountyLevel(p, IRON, team, nil) :: WheelRun.Level
			local twisted = W.new(iron.fighters, 7, iron.opts)
			local plain = W.new(iron.fighters, 7, WheelCampaign.options(3, 4))
			assert(twisted and plain, "both fights must make a run")
			expect(twisted.foe[1].maxHp > plain.foe[1].maxHp).toBe(true)
		end
	)

	it("does not change the campaign's tables for the next call", function()
		local p = player(25)
		local team = teamOf(p)
		local before = WheelCampaign.options(3, 4) :: W.Options
		local hp, dmg = before.foeHp, before.foeDmg
		WheelMode.bountyLevel(p, IRON, team, nil)
		WheelMode.bountyLevel(p, FURY, team, nil)
		WheelMode.bountyLevel(p, DROUGHT, team, nil)
		local after = WheelCampaign.options(3, 4) :: W.Options
		expect(after.foeHp).toBe(hp)
		expect(after.foeDmg).toBe(dmg)
		expect(after.redraws).toBeNil()
	end)

	it("takes a team of four with the Titan, and none that is not a team of one to four", function()
		local p = player(25)
		local team = teamOf(p)
		local four = table.clone(team)
		table.insert(four, team[1])
		expect((WheelMode.bountyLevel(p, 0, four, 4))).toBeTruthy()
		expect((WheelMode.bountyLevel(p, 0, {}, nil))).toBeNil()
		local five = table.clone(four)
		table.insert(five, team[2])
		expect((WheelMode.bountyLevel(p, 0, five, nil))).toBeNil()
	end)

	it("refuses a day that is not a whole day", function()
		local p = player(25)
		local team = teamOf(p)
		for _, day in { 0.5, 0 / 0, math.huge, -math.huge, "1" :: any } do
			local level, bounty = WheelMode.bountyLevel(p, day, team, nil)
			expect(level).toBeNil()
			expect(bounty).toBeNil()
		end
	end)
end)

describe("WheelMode tower", function()
	it("is climbed in the region under the highest the save may start, the first at the least", function()
		expect(WheelMode.towerStage(player(0))).toBe(1)
		expect(WheelMode.towerStage(player(10))).toBe(1)
		expect(WheelMode.towerStage(player(25))).toBe(2)
		expect(WheelMode.towerStage(player(300))).toBe(9)
		expect(WheelMode.towerStage(player(25))).toBe(RumbleCampaign.tower(player(25)).stage)
	end)

	it("starts a new climb on the region's first floor at full health, for a team of one to four", function()
		local p = player(25)
		local run = WheelMode.towerRun(p, 3, 50) :: WheelRun.Run
		expect(run.stage).toBe(2)
		expect(run.level).toBe(1)
		expect(run.at).toBe(50)
		expect(#run.stars).toBe(0)
		for _, share in run.hp do
			expect(share).toBe(1)
		end
		expect(WheelMode.towerRun(p, 0, 50)).toBeNil()
		expect(WheelMode.towerRun(p, 5, 50)).toBeNil()
	end)

	it("numbers a floor by its battle, the number the pay and the board count", function()
		local run = WheelMode.towerRun(player(25), 3, 0) :: WheelRun.Run
		expect(WheelMode.floor(run)).toBe(RumbleData.number(2, 1))
		run.level = 10
		expect(WheelMode.floor(run)).toBe(20)
	end)

	it("goes up a floor on a win, the health carried and healed as the campaign's", function()
		local run = WheelMode.towerRun(player(25), 3, 0) :: WheelRun.Run
		local shares = { 1, 0.5, 0 }
		local out = WheelMode.finish(run, "won", WON, shares, 9) :: WheelRun.Outcome
		local same = WheelRun.finish(run, "won", WON, shares, 9) :: WheelRun.Outcome
		expect(out.kind).toBe("next")
		local up = out.run :: WheelRun.Run
		expect(up.level).toBe(2)
		expect(up.hp[2]).toBe((same.run :: WheelRun.Run).hp[2])
		expect(up.hp[3]).toBe(W.K.pick.RISE)
		expect(WheelMode.floor(up)).toBe(RumbleData.number(2, 2))
	end)

	it("is cleared by the tenth floor's win", function()
		local run = WheelMode.towerRun(player(25), 3, 0) :: WheelRun.Run
		run.level, run.stars = 10, table.create(9, 3)
		local out = WheelMode.finish(run, "won", WON, { 1, 1, 1 }, 9) :: WheelRun.Outcome
		expect(out.kind).toBe("cleared")
		expect(#out.list).toBe(10)
		expect(out.run).toBeNil()
	end)

	it("ends the climb on a loss at any floor, the tenth too, where the campaign's boss is given a retry", function()
		local run = WheelMode.towerRun(player(25), 3, 0) :: WheelRun.Run
		for level = 1, 10 do
			run.level, run.stars = level, table.create(level - 1, 3)
			local out = WheelMode.finish(run, "lost", WON, { 0, 0, 0 }, 9) :: WheelRun.Outcome
			expect(out.kind).toBe("lost")
			expect(out.run).toBeNil()
			expect(#out.list).toBe(0)
		end
		expect((WheelRun.finish(run, "lost", WON, { 0, 0, 0 }, 9) :: WheelRun.Outcome).kind).toBe("retry")
	end)

	it("takes no result but a win or a loss, and leaves the run it was given as it was", function()
		local run = WheelMode.towerRun(player(25), 3, 0) :: WheelRun.Run
		expect(WheelMode.finish(run, "draw", WON, { 1, 1, 1 }, 9)).toBeNil()
		WheelMode.finish(run, "won", WON, { 0.2, 0.2, 0.2 }, 9)
		WheelMode.finish(run, "lost", WON, { 0, 0, 0 }, 9)
		expect(run.level).toBe(1)
		expect(run.hp[1]).toBe(1)
		expect(#run.stars).toBe(0)
	end)
end)
