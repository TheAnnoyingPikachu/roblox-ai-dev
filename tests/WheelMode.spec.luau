--!strict
-- WheelMode (decision 0199, P12a): the bounty's fight with its twist and the tower's floors. The pay is the card
-- campaign's (`claim` and `climbed`, pinned by RumbleCampaign.spec), so what is held here is what the Wheel adds: the
-- fight, its sizing and twist, the climb and where it ends.
local T = require("./framework")
local Rng = require("../src/shared/Rng")
local RumbleCampaign = require("../src/shared/RumbleCampaign")
local RumbleData = require("../src/shared/RumbleData")
local StationProgress = require("../src/shared/StationProgress")
local W = require("../src/shared/WheelDuelRules")
local WheelCampaign = require("../src/shared/WheelCampaign")
local WheelJudge = require("../src/shared/WheelJudge")
local WheelMode = require("../src/shared/WheelMode")
local WheelRun = require("../src/shared/WheelRun")
local WheelShow = require("../src/shared/WheelShow")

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

local function dice(seed: number): () -> number
	local x = seed * 7919 + 1
	return function()
		x = (x * 48271) % 2147483647
		return x / 2147483647
	end
end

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

describe("WheelMode the judge and the client's mirror (P12c)", function()
	-- The server's judge and the client's mirror of the same level, as Rumble.wheelMode and WheelRound make them.
	local function pair(level: WheelRun.Level, seed: number): (any, any)
		local judge = WheelJudge.new(level.fighters, level.fight, seed, 0, level.opts) :: WheelJudge.Judge
		local sheet = WheelRun.sheet(level)
		local mirror = W.new(sheet.fighters, seed, WheelShow.options(sheet.fight, sheet))
		return judge.run, mirror
	end

	it("gives a Drought bounty's judge and mirror no redraws, whichever animal has the stamina", function()
		for _, stamina in { false, true } do
			local p = player(25) -- (a save of its own each: `staminaTeam` trains one of the save's own animals)
			local team = if stamina then staminaTeam(p) else teamOf(p)
			local level = WheelMode.bountyLevel(p, DROUGHT, team, nil) :: WheelRun.Level
			local judged, mirrored = pair(level, 11)
			expect(judged.redraws).toBe(0)
			expect(mirrored.redraws).toBe(0)
		end
	end)

	it(
		"gives an Iron Legion or Fury bounty's judge and mirror the team's redraws, the stamina stat's second too",
		function()
			for _, day in { IRON, FURY } do
				local p, q = player(25), player(25) -- (staminaTeam trains one of its save's own animals)
				local plain = WheelMode.bountyLevel(p, day, teamOf(p), nil) :: WheelRun.Level
				local judged, mirrored = pair(plain, 11)
				expect(judged.redraws).toBe(W.K.reel.REDRAWS)
				expect(mirrored.redraws).toBe(W.K.reel.REDRAWS)
				local stamina = WheelMode.bountyLevel(q, day, staminaTeam(q), nil) :: WheelRun.Level
				local judgedS, mirroredS = pair(stamina, 11)
				expect(judgedS.redraws).toBe(W.K.reel.REDRAWS + 1)
				expect(mirroredS.redraws).toBe(W.K.reel.REDRAWS + 1)
			end
		end
	)

	it("keeps a Drought judge and its mirror equal through a whole fight, with no redraw offered", function()
		local p = player(25)
		local level = WheelMode.bountyLevel(p, DROUGHT, staminaTeam(p), nil) :: WheelRun.Level
		local judged, mirrored = pair(level, 3)
		local rnd, steps = dice(3), 0
		for _ = 1, 20000 do
			if WheelRun.verdict(judged) ~= nil then
				break
			end
			expect(judged.redraws).toBe(0)
			expect(mirrored.redraws).toBe(judged.redraws)
			local input = WheelShow.bot(judged, { hit = 0.7, aim = 0.5 }, rnd)
			expect((W.apply(judged, input))).toBe(true)
			expect((W.apply(mirrored, input))).toBe(true)
			steps += 1
		end
		expect(steps > 20).toBeTruthy() -- (a fight, not the first step)
	end)

	it("hands the run the level was made from: the bounty's level, every animal at full health", function()
		local p = player(25)
		local team = teamOf(p)
		for day = 0, 9 do
			local level, bounty, run = WheelMode.bountyLevel(p, day, team, nil)
			assert(level and bounty and run, "a bounty")
			expect(run.stage).toBe(level.stage)
			expect(run.level).toBe(bounty.level)
			expect(#run.hp).toBe(#team)
			for _, share in run.hp do
				expect(share).toBe(1)
			end
			expect(#run.stars).toBe(bounty.level - 1)
		end
		local none, noBounty, noRun = WheelMode.bountyLevel(p, 0, {}, nil)
		expect(none).toBeNil()
		expect(noBounty).toBeNil()
		expect(noRun).toBeNil()
	end)
end)

describe("WheelMode the save's reel cards on the bounty's fighters (P11d)", function()
	local function pair(level: WheelRun.Level, seed: number): (any, any)
		local judge = WheelJudge.new(level.fighters, level.fight, seed, 0, level.opts) :: WheelJudge.Judge
		local sheet = WheelRun.sheet(level)
		return judge.run, W.new(sheet.fighters, seed, WheelShow.options(sheet.fight, sheet))
	end

	it("fits them as the campaign's level does, under the twist, and plays them in the judge and the mirror", function()
		for _, day in { IRON, FURY, DROUGHT } do
			local p, q = player(25), player(25)
			StationProgress.addReels(q, { "amp3", "dbl", "steady" })
			local plain = WheelMode.bountyLevel(p, day, staminaTeam(p), nil) :: WheelRun.Level
			local level = WheelMode.bountyLevel(q, day, staminaTeam(q), nil) :: WheelRun.Level
			expect(level.opts.foeHp).toBe(plain.opts.foeHp)
			expect(level.opts.foeDmg).toBe(plain.opts.foeDmg)
			expect(level.opts.redraws).toBe(plain.opts.redraws)
			for i, f in level.fighters do
				expect(plain.fighters[i].bot).toBeNil()
				expect(f.have).toBe(plain.fighters[i].have)
				expect(f.spare).toBe(plain.fighters[i].spare)
				expect(f.spare).toBe(day ~= DROUGHT and i == 2) -- (the stamina animal's second redraw, which Drought takes)
				expect(#(f.bot :: { string })).toBe(10)
			end
			local judged, mirrored = pair(level, 3)
			for i, u in judged.me do
				expect(table.concat(mirrored.me[i].bot, ",")).toBe(table.concat(u.bot, ","))
			end
			expect(judged.me[1].bot[10]).toBe("amp3")
			expect(judged.me[2].bot[10]).toBe("dbl")
			expect(judged.me[3].bot[10]).toBe("steady")
		end
	end)
end)

describe("WheelMode.outcome (P12c)", function()
	local function at(stage: number, level: number): WheelRun.Run
		local run = WheelRun.new(stage, 3, 0) :: WheelRun.Run
		run.level, run.stars = level, table.create(level - 1, 3)
		return run
	end
	local SHARES = { 0.5, 0.8, 1 }

	it("is the campaign's own finish for the campaign", function()
		for _, level in { 1, 7, 10 } do
			for _, result in { "won", "lost" } do
				local want = WheelRun.finish(at(4, level), result, WON, SHARES, 50) :: WheelRun.Outcome
				local got = WheelMode.outcome("campaign", at(4, level), result, WON, SHARES, 50) :: WheelRun.Outcome
				expect(got.kind).toBe(want.kind)
				expect(got.stars).toBe(want.stars)
				expect(#got.list).toBe(#want.list)
				expect((got.run or {} :: any).level).toBe((want.run or {} :: any).level)
			end
		end
	end)

	it("is the tower's finish for the tower: the tenth floor's loss is a loss, not the boss's retry", function()
		local lost = WheelMode.outcome("tower", at(4, 10), "lost", WON, SHARES, 50) :: WheelRun.Outcome
		expect(lost.kind).toBe("lost")
		expect(lost.run).toBeNil()
		local campaign = WheelMode.outcome("campaign", at(4, 10), "lost", WON, SHARES, 50) :: WheelRun.Outcome
		expect(campaign.kind).toBe("retry")
		local up = WheelMode.outcome("tower", at(4, 3), "won", WON, SHARES, 50) :: WheelRun.Outcome
		expect(up.kind).toBe("next")
		expect((up.run :: WheelRun.Run).level).toBe(4)
		local top = WheelMode.outcome("tower", at(4, 10), "won", WON, SHARES, 50) :: WheelRun.Outcome
		expect(top.kind).toBe("cleared")
		expect(top.run).toBeNil()
	end)

	it("is one fight for the bounty: a win clears it, a loss ends it, and neither goes on", function()
		for level = 4, 8 do
			local won = WheelMode.outcome("bounty", at(4, level), "won", WON, SHARES, 50) :: WheelRun.Outcome
			expect(won.kind).toBe("cleared")
			expect(won.run).toBeNil()
			expect(won.stars).toBe(0)
			expect(#won.list).toBe(0)
			local lost = WheelMode.outcome("bounty", at(4, level), "lost", WON, SHARES, 50) :: WheelRun.Outcome
			expect(lost.kind).toBe("lost")
			expect(lost.run).toBeNil()
		end
	end)

	it("takes no kind but those three and no result but a win or a loss", function()
		expect(WheelMode.outcome("daily", at(4, 5), "won", WON, SHARES, 50)).toBeNil()
		expect(WheelMode.outcome("", at(4, 5), "won", WON, SHARES, 50)).toBeNil()
		for _, kind in { "campaign", "bounty", "tower" } do
			expect(WheelMode.outcome(kind, at(4, 5), "draw", WON, SHARES, 50)).toBeNil()
		end
	end)

	it("leaves the run it is given as it was", function()
		local run = at(4, 5)
		local before = table.clone(run.hp)
		for _, kind in { "campaign", "bounty", "tower" } do
			WheelMode.outcome(kind, run, "won", WON, SHARES, 50)
			WheelMode.outcome(kind, run, "lost", WON, SHARES, 50)
		end
		expect(run.level).toBe(5)
		for i, share in before do
			expect(run.hp[i]).toBe(share)
		end
		expect(#run.stars).toBe(4)
	end)
end)

describe("WheelMode what a bounty and a climb pay (P12c)", function()
	-- The host pays them with `claim` and `climbed` and no other: neither may move what the campaign's levels do.
	local function campaignOf(p: Profile): string
		return `${p.best} ${p.stars} ${p.won} ${if p.run then "run" else "none"}`
	end

	it("leaves the best, the stars, the levels won and the kept run alone, for a bounty", function()
		local p = player(25)
		local before = campaignOf(p)
		local _, bounty = WheelMode.bounty(p, 3)
		local _, ok, _, prize = RumbleCampaign.claim(p, 3, bounty, Rng.seed(1, 2, 3))
		expect(ok).toBe(true)
		expect(prize ~= nil).toBe(true)
		expect(campaignOf(p)).toBe(before)
		expect(p.bounty).toBe(3)
	end)

	it("leaves the best, the stars, the levels won and the kept run alone, for each floor of a climb", function()
		local p = player(25)
		local before = campaignOf(p)
		local stage = WheelMode.towerStage(p)
		local coins = 0
		for level = 1, 10 do
			coins += RumbleCampaign.climbed(p, RumbleData.number(stage, level), 7, false)
		end
		expect(coins > 0).toBeTruthy() -- (the fifth and the tenth floor pay)
		expect(campaignOf(p)).toBe(before)
		expect((p.tower :: any).best).toBe(RumbleData.number(stage, 10))
	end)
end)

describe("WheelMode the redraws the judge and the mirror are made with (P12c)", function()
	local FIGHT = W.DEFAULT_FIGHTS[1]

	it("makes the rules' options from a fight and its sizing, and the redraws of a run from them", function()
		local plain = WheelShow.options(FIGHT, nil)
		expect(#(plain.fights :: { W.Fight })).toBe(1)
		expect((plain.fights :: { W.Fight })[1]).toBe(FIGHT)
		expect(plain.foeHp).toBeNil()
		expect(plain.foeDmg).toBeNil()
		expect(plain.redraws).toBeNil()
		local sized = WheelShow.options(FIGHT, { foeHp = 1.5, foeDmg = 1.4, redraws = 0 })
		expect(sized.foeHp).toBe(1.5)
		expect(sized.foeDmg).toBe(1.4)
		expect(sized.redraws).toBe(0)
		local function redraws(sizing: WheelShow.Sizing?): number
			local run = W.new(W.DEFAULT_TEAM, 3, WheelShow.options(FIGHT, sizing))
			assert(run, "the default team makes a run")
			return run.redraws
		end
		expect(redraws(nil)).toBe(W.K.reel.REDRAWS)
		expect(redraws({ foeHp = 1.2 })).toBe(W.K.reel.REDRAWS)
		expect(redraws({ redraws = 0 })).toBe(0)
	end)

	it(
		"gives the judge the redraws it is given, the rules' own when none, and refuses what the rules refuse",
		function()
			local function judge(opts: WheelShow.Sizing?): (WheelJudge.Judge?, string?)
				return WheelJudge.new(W.DEFAULT_TEAM, FIGHT, 7, 0, opts)
			end
			expect((judge(nil) :: WheelJudge.Judge).run.redraws).toBe(W.K.reel.REDRAWS)
			expect((judge({ foeHp = 1.2 }) :: WheelJudge.Judge).run.redraws).toBe(W.K.reel.REDRAWS)
			expect((judge({ redraws = 0 }) :: WheelJudge.Judge).run.redraws).toBe(0)
			for _, bad in { -1, W.K.reel.REDRAWS + 1, 0.5 } do
				local refused, why = judge({ redraws = bad })
				expect(refused).toBeNil()
				expect(why).toBe("options")
			end
		end
	)

	it(
		"sends a level's sizing as it is: the fighters, the fight, foeHp, foeDmg and redraws if it names them",
		function()
			for _, at_ in { { 1, 1 }, { 3, 7 }, { 10, 10 } } do
				local team, titan = WheelCampaign.reference(at_[1])
				local run = WheelRun.new(at_[1], #team, 0) :: WheelRun.Run
				run.level = at_[2]
				local lv = WheelRun.level(run, team, titan) :: WheelRun.Level
				local sheet = WheelRun.sheet(lv)
				expect(sheet.fighters).toBe(lv.fighters)
				expect(sheet.fight).toBe(lv.fight)
				expect(sheet.foeHp).toBe(lv.opts.foeHp)
				expect(sheet.foeDmg).toBe(lv.opts.foeDmg)
				expect(sheet.redraws).toBeNil() -- (a campaign level has the rules' own redraws)
				lv.opts.redraws = 0
				expect(WheelRun.sheet(lv).redraws).toBe(0)
			end
		end
	)
end)

describe("WheelMode.about (P12d)", function()
	it(
		"words each twist, Drought for the Wheel's redraws, the others as the card combat does, and nothing for a stranger",
		function()
			expect(WheelMode.about("drought")).toBe("No redraws, not even from stamina")
			expect(WheelMode.about("iron")).toBe(RumbleData.TWISTS.iron.about)
			expect(WheelMode.about("fury")).toBe(RumbleData.TWISTS.fury.about)
			expect(WheelMode.about("nothing")).toBe("")
			for twist in RumbleData.TWISTS do
				expect(#WheelMode.about(twist) > 0).toBe(true)
			end
		end
	)
end)

describe("WheelMode.nextRun (P12c)", function()
	local function at(stage: number, level: number): WheelRun.Run
		local run = WheelRun.new(stage, 3, 0) :: WheelRun.Run
		run.level, run.stars = level, table.create(level - 1, 3)
		return run
	end
	local SHARES = { 0.5, 0.8, 1 }
	local function out(kind: string, level: number, result: string): WheelRun.Outcome
		return WheelMode.outcome(kind, at(4, level), result, WON, SHARES, 50) :: WheelRun.Outcome
	end

	it("goes on with the run a won campaign level or the boss's retry leaves", function()
		for _, case in { { 3, "won", 4 }, { 10, "lost", 10 } } do
			local done = out("campaign", case[1], case[2])
			local run, why = WheelMode.nextRun("campaign", 4, 3, done, 60)
			expect(run).toBe(done.run)
			expect(why).toBeNil()
			expect((run :: WheelRun.Run).level).toBe(case[3])
		end
	end)

	it(
		"starts a cleared or lost campaign region again from level 1, and refuses a region or team that makes none",
		function()
			for _, case in { { 10, "won" }, { 5, "lost" } } do
				local done = out("campaign", case[1], case[2])
				expect(done.run).toBeNil()
				local run = WheelMode.nextRun("campaign", 4, 3, done, 60) :: WheelRun.Run
				expect(run.stage).toBe(4)
				expect(run.level).toBe(1)
				expect(#run.hp).toBe(3)
				expect(run.at).toBe(60)
			end
			local lost = out("campaign", 5, "lost")
			local none, why = WheelMode.nextRun("campaign", 4, 0, lost, 60)
			expect(none).toBeNil()
			expect(why).toBe("run")
			expect((WheelMode.nextRun("campaign", 99, 3, lost, 60))).toBeNil()
		end
	)

	it("takes a climb up a floor on a win and ends it on a loss or at the top, never starting it again", function()
		local up = out("tower", 3, "won")
		expect(WheelMode.nextRun("tower", 4, 3, up, 60)).toBe(up.run)
		for _, done in { out("tower", 3, "lost"), out("tower", 10, "lost"), out("tower", 10, "won") } do
			expect(done.run).toBeNil()
			local run, why = WheelMode.nextRun("tower", 4, 3, done, 60)
			expect(run).toBeNil()
			expect(why).toBe("over")
		end
	end)

	it("never goes on after a bounty, which is one fight, nor for a kind that is not one", function()
		for _, result in { "won", "lost" } do
			local run, why = WheelMode.nextRun("bounty", 4, 3, out("bounty", 5, result), 60)
			expect(run).toBeNil()
			expect(why).toBe("over")
		end
		-- (a bounty handed a run still does not go on, nor does a kind nobody made)
		local up = out("tower", 3, "won")
		expect((WheelMode.nextRun("bounty", 4, 3, up, 60))).toBeNil()
		expect((WheelMode.nextRun("daily", 4, 3, up, 60))).toBeNil()
		expect((WheelMode.nextRun("", 4, 3, up, 60))).toBeNil()
	end)
end)

describe("WheelMode.outcome the intro's lesson (P13c)", function()
	local run = WheelRun.new(1, 4, 0) :: WheelRun.Run
	local SHARES = { 1, 1, 1, 1 }

	it("is its own outcome for a win: no stars, no list, no run to go on with", function()
		local out = WheelMode.outcome("lesson", run, "won", WON, SHARES, 50) :: WheelRun.Outcome
		expect(out.kind).toBe("lesson")
		expect(out.stars).toBe(0)
		expect(#out.list).toBe(0)
		expect(out.run).toBeNil()
	end)

	it("has no loss and no other result: it cannot be lost", function()
		expect(WheelMode.outcome("lesson", run, "lost", WON, SHARES, 50)).toBeNil()
		expect(WheelMode.outcome("lesson", run, "draw", WON, SHARES, 50)).toBeNil()
	end)

	it("never goes on to another level, whatever the outcome", function()
		local out = WheelMode.outcome("lesson", run, "won", WON, SHARES, 50) :: WheelRun.Outcome
		local next, why = WheelMode.nextRun("lesson", 1, 4, out, 60)
		expect(next).toBeNil()
		expect(why).toBe("over")
	end)

	it("leaves the run it is given as it was", function()
		WheelMode.outcome("lesson", run, "won", WON, SHARES, 50)
		expect(run.level).toBe(1)
		expect(#run.stars).toBe(0)
	end)
end)
