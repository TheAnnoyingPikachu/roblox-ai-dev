--!strict
-- WheelRun (decision 0199, P10a): a person's walk through a region level by level: its health carried, healed and
-- floored, its stars, the boss's one retry, what is kept for an hour, and the clocks' numbers; then whole regions
-- played through it by bots with the real rules.
local T = require("./framework")
local W = require("../src/shared/WheelDuelRules")
local ReelCards = require("../src/shared/ReelCards")
local WheelCampaign = require("../src/shared/WheelCampaign")
local StationIntro = require("../src/shared/StationIntro")
local WheelJudge = require("../src/shared/WheelJudge")
local WheelLesson = require("../src/shared/WheelLesson")
local WheelRun = require("../src/shared/WheelRun")
local WheelShow = require("../src/shared/WheelShow")
local RumbleRules = require("../src/shared/RumbleRules")
local StationProgress = require("../src/shared/StationProgress")

local describe, it, expect = T.describe, T.it, T.expect

local REGIONS, LEVELS = WheelRun.REGIONS, WheelRun.LEVELS

local function make(stage: number, size: number?, now: number?): WheelRun.Run
	return WheelRun.new(stage, size or 3, now or 100) :: WheelRun.Run
end

-- A run at `level` of `stage` for a team of `size`, its animals at `hp` shares and `stars` behind it.
local function at(stage: number, level: number, hp: { number }, stars: { number }?): WheelRun.Run
	local run = make(stage, #hp)
	run.level, run.hp = level, hp
	local list = stars or {}
	if stars == nil then
		for i = 1, level - 1 do
			list[i] = 3
		end
	end
	run.stars = list
	return run
end

local WON = { qtes = 10, landed = 10, fell = 0 } -- (three stars: every beat landed, nobody down)
local FELL = { qtes = 10, landed = 10, fell = 1 } -- (two: the share is there, one animal went down)
local FEW = { qtes = 10, landed = 1, fell = 1 } -- (one)

local function sum(list: { number }): number
	local n = 0
	for _, x in list do
		n += x
	end
	return n
end

describe("WheelRun a new run and a kept one", function()
	it("starts at level 1 with every animal whole, no stars and no retry, for the region and the size", function()
		for stage = 1, REGIONS do
			for size = 1, 4 do
				local run = WheelRun.new(stage, size, 50) :: WheelRun.Run
				expect(run.stage).toBe(stage)
				expect(run.level).toBe(1)
				expect(#run.hp).toBe(size)
				expect(sum(run.hp)).toBe(size)
				expect(#run.stars).toBe(0)
				expect(run.retry).toBeNil()
				expect(run.at).toBe(50)
			end
		end
	end)

	it("makes no run for a region, size or time that is not one", function()
		local bads: { { any } } = {
			{ 0, 3, 0 },
			{ 11, 3, 0 },
			{ 1.5, 3, 0 },
			{ "1", 3, 0 },
			{ 0 / 0, 3, 0 },
			{ 1, 0, 0 },
			{ 1, 5, 0 },
			{ 1, 2.5, 0 },
			{ 1, 3, 0 / 0 },
			{ 1, 3, math.huge },
			{ 1, 3, "now" },
		}
		for _, bad in bads do
			expect(WheelRun.new(bad[1], bad[2], bad[3])).toBeNil()
		end
	end)

	it("keeps a run for an hour from when it was kept, for its region and the team's size only", function()
		local run = at(4, 6, { 0.5, 1, 0.3 })
		run.at = 1000
		expect(WheelRun.kept(run, 4, 3, 1000) ~= nil).toBeTruthy()
		expect(WheelRun.kept(run, 4, 3, 1000 + 3600) ~= nil).toBeTruthy() -- (an hour to the second)
		expect(WheelRun.kept(run, 4, 3, 1000 + 3601)).toBeNil()
		expect(WheelRun.kept(run, 5, 3, 1000)).toBeNil() -- another region
		expect(WheelRun.kept(run, 4, 4, 1000)).toBeNil() -- another size (the Titan came or went)
		expect(WheelRun.kept(run, 4, 2, 1000)).toBeNil()
		expect(WheelRun.kept(nil, 4, 3, 1000)).toBeNil()
		expect(WheelRun.kept(run, 4, 3, 0 / 0)).toBeNil()
	end)

	it("hands out copies: changing a run that was kept never changes the one it was kept from", function()
		local run = at(2, 4, { 0.5, 0.6, 0.7 })
		run.at = 5
		local k = WheelRun.kept(run, 2, 3, 6) :: WheelRun.Run
		k.hp[1], k.stars[1], k.level, k.retry = 0.1, 1, 9, true
		expect(run.hp[1]).toBe(0.5)
		expect(run.stars[1]).toBe(3)
		expect(run.level).toBe(4)
		expect(run.retry).toBeNil()
		local again = WheelRun.keep(run, 77)
		again.hp[2] = 0
		expect(again.at).toBe(77)
		expect(run.at).toBe(5)
		expect(run.hp[2]).toBe(0.6)
	end)

	it("keeps every field of a run: region, level, health, stars, the retry flag and when it was kept", function()
		local stars = { 3, 2, 3, 1, 2, 3, 2, 2, 3 }
		local run = at(4, 10, { 0.5, 0.6, 0.7 }, stars)
		run.retry, run.at = true, 5
		local function same(r: WheelRun.Run?, when: number)
			local k = r :: WheelRun.Run
			expect(k.stage).toBe(4)
			expect(k.level).toBe(10)
			expect(k.retry).toBe(true)
			expect(k.at).toBe(when)
			expect(#k.hp).toBe(3)
			expect(k.hp[3]).toBe(0.7)
			expect(#k.stars).toBe(9)
			expect(k.stars[4]).toBe(1)
		end
		same(WheelRun.kept(run, 4, 3, 6), 5)
		same(WheelRun.keep(run, 77), 77)
		same((WheelRun.start(run, 4, 3, 6)), 5)
	end)

	it("starts a run: the kept one resumed, else a new one at level 1", function()
		local run = at(3, 5, { 0.4, 0.4, 0.4 })
		run.at = 10
		local resumed, yes = WheelRun.start(run, 3, 3, 20)
		expect(yes).toBe(true)
		expect((resumed :: WheelRun.Run).level).toBe(5)
		local fresh, no = WheelRun.start(run, 3, 3, 10 + 4000) -- (stale)
		expect(no).toBe(false)
		expect((fresh :: WheelRun.Run).level).toBe(1)
		local other, also = WheelRun.start(run, 6, 3, 20)
		expect(also).toBe(false)
		expect((other :: WheelRun.Run).stage).toBe(6)
		local none, why = WheelRun.start(nil, 99, 3, 20)
		expect(none).toBeNil()
		expect(why).toBe(false)
	end)
end)

describe("WheelRun the sheet the client is sent", function()
	it("carries the sizing the judge was made from, the QTE assist and the lesson with it", function()
		local lv: any = {
			stage = 1,
			level = 1,
			fighters = {},
			fight = W.DEFAULT_FIGHTS[1],
			opts = { foeHp = 2, foeDmg = 3, redraws = 0, lesson = true, assist = true },
		}
		local sheet = WheelRun.sheet(lv)
		expect(sheet.foeHp).toBe(2)
		expect(sheet.foeDmg).toBe(3)
		expect(sheet.redraws).toBe(0)
		expect(sheet.lesson).toBe(true)
		expect(sheet.assist).toBe(true)
		lv.opts = { foeHp = 1 }
		expect(WheelRun.sheet(lv).assist).toBeNil()
	end)
end)

describe("WheelRun the QTE assist of a level (decision 0199, P14b)", function()
	local function levelOf(stage: number): WheelRun.Level
		local team, titan = WheelCampaign.reference(stage)
		return WheelRun.level(make(stage, #team), team, titan) :: WheelRun.Level
	end

	it("sets it for a true, on the level's own sizing and nothing else, and hands the level back", function()
		local lv = levelOf(3)
		local before: { any } = { lv.opts.foeHp, lv.opts.foeDmg, lv.opts.redraws, lv.opts.lesson }
		expect(WheelRun.assisted(lv, true)).toBe(lv)
		expect(lv.opts.assist).toBe(true)
		expect(lv.opts.foeHp).toBe(before[1])
		expect(lv.opts.foeDmg).toBe(before[2])
		expect(lv.opts.redraws).toBe(before[3])
		expect(lv.opts.lesson).toBe(before[4])
	end)

	it("leaves a level alone for anything but a true", function()
		for _, no in { false, "yes", 1, 0, {} } :: { any } do
			local lv = levelOf(1)
			WheelRun.assisted(lv, no)
			expect(lv.opts.assist).toBeNil()
		end
		local lv = levelOf(1)
		WheelRun.assisted(lv, nil)
		expect(lv.opts.assist).toBeNil()
	end)

	it("never leaks from one person's level to another's: each level's sizing is its own table", function()
		local a, b = levelOf(2), levelOf(2)
		WheelRun.assisted(a, true)
		expect(a.opts.assist).toBe(true)
		expect(b.opts.assist).toBeNil()
		expect(levelOf(2).opts.assist).toBeNil() -- (and the next one made is plain)
		local team = StationIntro.team()
		local one = WheelLesson.level(team, #team)
		WheelRun.assisted(one, true)
		expect(one.opts.lesson).toBe(true) -- (the lesson stays the lesson)
		expect(WheelLesson.level(team, #team).opts.assist).toBeNil()
	end)

	it(
		"reaches the judge's run and the client's sheet, on the lesson and on a campaign level, and only when set",
		function()
			local team = StationIntro.team()
			for _, lv in { levelOf(4), WheelLesson.level(team, #team) } do
				local plain = WheelJudge.new(lv.fighters, lv.fight, 5, 0, lv.opts) :: WheelJudge.Judge
				expect(plain.run.assist).toBe(false)
				expect(WheelRun.sheet(lv).assist).toBeNil()
				WheelRun.assisted(lv, true)
				local judge = WheelJudge.new(lv.fighters, lv.fight, 5, 0, lv.opts) :: WheelJudge.Judge
				expect(judge.run.assist).toBe(true)
				expect(WheelRun.sheet(lv).assist).toBe(true)
				local mirror = W.new(lv.fighters, 5, WheelShow.options(lv.fight, WheelRun.sheet(lv)))
				expect((mirror :: any).assist).toBe(true) -- (the client's twin is made from the sheet)
			end
		end
	)
end)

describe("WheelRun the level to fight", function()
	it("builds the campaign's fight and sizing for the battle, and the team's fighters at their real stats", function()
		for _, at_ in { { 1, 1 }, { 3, 7 }, { 7, 10 }, { 10, 9 } } do
			local stage, level = at_[1], at_[2]
			local team, titan = WheelCampaign.reference(stage)
			local run = make(stage, #team)
			run.level = level
			local lv = WheelRun.level(run, team, titan) :: WheelRun.Level
			local want = WheelCampaign.options(stage, level) :: W.Options
			expect(lv.stage).toBe(stage)
			expect(lv.level).toBe(level)
			expect(lv.opts.foeHp).toBe(want.foeHp)
			expect(lv.opts.foeDmg).toBe(want.foeDmg)
			expect(#lv.fight.foes).toBe(#(want.fights :: { W.Fight })[1].foes)
			expect(lv.fight.name).toBe((want.fights :: { W.Fight })[1].name)
			local base = WheelShow.fighters(team, titan)
			expect(#lv.fighters).toBe(#base)
			for i, f in lv.fighters do
				expect(f.hp).toBe(base[i].hp)
				expect(f.id).toBe(base[i].id)
				expect(f.guard).toBe(base[i].guard)
			end
		end
	end)

	it(
		"starts every animal whole on a new run, and on the health carried (at least a quarter of its most) after",
		function()
			local team, titan = WheelCampaign.reference(5)
			local run = at(5, 4, { 1, 0.5, 0.1, 0 })
			local lv = WheelRun.level(run, team, titan) :: WheelRun.Level
			local base = WheelShow.fighters(team, titan)
			expect(lv.fighters[1].have).toBe(base[1].hp)
			expect(lv.fighters[2].have).toBe(math.round(base[2].hp * 0.5))
			expect(lv.fighters[3].have).toBe(math.ceil(base[3].hp * 0.25)) -- (the floor lifts a tenth)
			expect(lv.fighters[4].have).toBe(math.ceil(base[4].hp * 0.25)) -- (and one that fell, at nothing)
			local whole = WheelRun.level(make(5, 4), team, titan) :: WheelRun.Level
			for i, f in whole.fighters do
				expect(f.have).toBe(base[i].hp)
			end
			-- the rules take them, hurt, with their most health unchanged
			local rules = W.new(lv.fighters, 1, lv.opts)
			expect(rules ~= nil).toBeTruthy()
			for i, u in (rules :: any).me do
				expect(u.maxHp).toBe(base[i].hp)
				expect(u.hp).toBe(lv.fighters[i].have)
				expect(u.down).toBe(false)
			end
			expect((rules :: any).me[2].hp < (rules :: any).me[2].maxHp).toBeTruthy()
		end
	)

	it(
		"rounds the health carried to the nearest hit point: six tenths of a point is a whole one, four tenths is not",
		function()
			local team, titan = WheelCampaign.reference(5)
			local base = WheelShow.fighters(team, titan)
			local up, down = {}, {}
			for i, f in base do
				up[i] = (math.floor(f.hp / 2) + 0.6) / f.hp
				down[i] = (math.floor(f.hp / 2) + 0.4) / f.hp
			end
			local a = WheelRun.level(at(5, 4, up), team, titan) :: WheelRun.Level
			local b = WheelRun.level(at(5, 4, down), team, titan) :: WheelRun.Level
			for i, f in base do
				expect(a.fighters[i].have).toBe(math.floor(f.hp / 2) + 1)
				expect(b.fighters[i].have).toBe(math.floor(f.hp / 2))
			end
		end
	)

	it("never starts an animal over its most health or under a quarter of it, whatever the share", function()
		local team, titan = WheelCampaign.reference(2)
		local base = WheelShow.fighters(team, titan)
		for _, share in { -1, 0, 0.001, 0.24, 0.25, 0.26, 0.999, 1, 1.5 } do
			local run = at(2, 3, { share, share, share })
			local lv = WheelRun.level(run, team, titan) :: WheelRun.Level
			for i, f in lv.fighters do
				expect(f.have :: number >= math.ceil(base[i].hp * 0.25)).toBeTruthy()
				expect(f.have :: number <= base[i].hp).toBeTruthy()
			end
		end
	end)

	it("makes no level for a team of another size or a run at a level that is not one", function()
		local team, titan = WheelCampaign.reference(5)
		expect(WheelRun.level(make(5, 3), team, titan)).toBeNil()
		local five = make(5, 4)
		five.hp = { 1, 1, 1, 1, 1 }
		expect(WheelRun.level(five, team, titan)).toBeNil()
		local run = make(5, #team)
		run.level = 11
		expect(WheelRun.level(run, team, titan)).toBeNil()
	end)

	it("fits the saved reel cards onto the fighters and leaves the rest of the level as it was (P11d)", function()
		local team, titan = WheelCampaign.reference(5)
		local run = at(5, 4, { 1, 0.5, 0.1, 0 })
		local plain = WheelRun.level(run, team, titan) :: WheelRun.Level
		local reels = { amp3 = 1, dbl = 1, steady = 3 }
		local worn = WheelRun.level(run, team, titan, reels) :: WheelRun.Level
		expect(#worn.fighters).toBe(#plain.fighters)
		for i, f in worn.fighters do
			local base = plain.fighters[i]
			expect(f.id).toBe(base.id)
			expect(f.hp).toBe(base.hp)
			expect(f.have).toBe(base.have) -- (the health carried is the run's, whatever the fighter wears)
			expect(f.guard).toBe(base.guard)
			expect(base.bot).toBeNil()
		end
		local function lastOf(i: number): string
			local bot = worn.fighters[i].bot :: { string }
			return bot[#bot]
		end
		expect(lastOf(1)).toBe("amp3")
		expect(lastOf(2)).toBe("dbl")
		expect(lastOf(3)).toBe("steady")
		expect(lastOf(4)).toBe("steady")
		expect(worn.fight.name).toBe(plain.fight.name)
		expect(worn.opts.foeHp).toBe(plain.opts.foeHp)
		expect(reels.amp3).toBe(1) -- (the person's own table is never taken from)
		expect(reels.steady).toBe(3)
	end)

	it("makes the very plain level for a person with no cards, or with the cards left out", function()
		local team, titan = WheelCampaign.reference(5)
		local run = make(5, #team)
		for _, reels in { {}, { amp3 = 0, dbl = -4, nonsense = 9 } } do
			local lv = WheelRun.level(run, team, titan, reels) :: WheelRun.Level
			for _, f in lv.fighters do
				expect(f.bot).toBeNil()
			end
		end
		for _, f in (WheelRun.level(run, team, titan) :: WheelRun.Level).fighters do
			expect(f.bot).toBeNil()
		end
	end)

	it("sends the cards in the sheet, so the judge and the client's mirror play the same reels (P11d)", function()
		local team, titan = WheelCampaign.reference(7)
		local lv = WheelRun.level(make(7, #team), team, titan, { amp3 = 2, clutch = 1, net = 4 }) :: WheelRun.Level
		local sheet = WheelRun.sheet(lv)
		local judge = WheelJudge.new(lv.fighters, lv.fight, 9, 0, lv.opts) :: WheelJudge.Judge
		local mirror = W.new(sheet.fighters, 9, WheelShow.options(sheet.fight, sheet))
		expect(mirror ~= nil).toBeTruthy()
		local mine = (mirror :: any).me
		local theirs = judge.run.me
		expect(#mine).toBe(#theirs)
		local want = { "amp3", "amp3", "clutch", "net" } -- (one card each, the best in stock first: two amp3 are two animals')
		for i, u in theirs do
			expect(table.concat(mine[i].bot, ",")).toBe(table.concat(u.bot, ","))
			expect(#u.bot).toBe(10)
			expect(u.bot[10]).toBe(want[i])
		end
	end)

	it("makes a fresh fight each time: changing one never changes the next", function()
		local team, titan = WheelCampaign.reference(3)
		local run = make(3, #team)
		local a = WheelRun.level(run, team, titan) :: WheelRun.Level
		a.fight.foes[1].hp = 1
		a.fighters[1].hp = 1
		table.insert(a.fight.top, "skull")
		local b = WheelRun.level(run, team, titan) :: WheelRun.Level
		expect(b.fight.foes[1].hp > 1).toBeTruthy()
		expect(b.fighters[1].hp > 1).toBeTruthy()
		expect(#b.fight.top).toBe(#(WheelCampaign.fight(3, 1) :: W.Fight).top)
	end)
end)

describe("WheelRun how a fight moves the run on", function()
	it(
		"goes on to the next level after a win, with the stars so far, and leaves the run it was given as it was",
		function()
			local run = at(2, 3, { 1, 1, 1 }, { 3, 2 })
			run.at = 5
			local out = WheelRun.finish(run, "won", WON, { 0.5, 0.5, 0.5 }, 99) :: WheelRun.Outcome
			expect(out.kind).toBe("next")
			expect(out.stars).toBe(3)
			expect(table.concat(out.list, ",")).toBe("3,2,3")
			local nxt = out.run :: WheelRun.Run
			expect(nxt.level).toBe(4)
			expect(nxt.stage).toBe(2)
			expect(table.concat(nxt.stars, ",")).toBe("3,2,3")
			expect(nxt.at).toBe(99)
			expect(nxt.retry).toBeNil()
			-- the run it was given is as it was
			expect(run.level).toBe(3)
			expect(#run.stars).toBe(2)
			expect(run.at).toBe(5)
			expect(run.hp[1]).toBe(1)
			-- and its lists are its own
			nxt.stars[1], nxt.hp[1] = 1, 0
			expect(out.list[1]).toBe(3)
		end
	)

	it(
		"scores the stars of the level as WheelCampaign does: the win, nobody down, the share of beats landed",
		function()
			for stage = 1, REGIONS do
				local function stars(stats: any): number
					local run = at(stage, 2, { 1, 1, 1 })
					return (WheelRun.finish(run, "won", stats, { 1, 1, 1 }, 0) :: WheelRun.Outcome).stars
				end
				expect(stars(WON)).toBe(WheelCampaign.stars("won", WON, stage))
				expect(stars(WON)).toBe(3)
				expect(stars(FELL)).toBe(2)
				expect(stars(FEW)).toBe(1)
			end
		end
	)

	it(
		"scores the third star against the region's own share, as WheelCampaign does: one beat either side of it",
		function()
			for stage = 1, REGIONS do
				local landed = math.floor(WheelCampaign.THIRD[stage] * 100 + 0.5)
				local function stars(n: number): number
					local stats = { qtes = 100, landed = n, fell = 0 }
					local out =
						WheelRun.finish(at(stage, 2, { 1, 1, 1 }), "won", stats, { 1, 1, 1 }, 0) :: WheelRun.Outcome
					expect(out.stars).toBe(WheelCampaign.stars("won", stats, stage))
					return out.stars
				end
				expect(stars(landed)).toBe(3)
				expect(stars(landed - 1)).toBe(2)
			end
		end
	)

	it("heals a team after a win by 40% of its health, a fallen animal back at 30%, and not past whole", function()
		local run = at(1, 1, { 1, 1, 1, 1 })
		local out = WheelRun.finish(run, "won", WON, { 0.5, 0.7, 1, 0 }, 0) :: WheelRun.Outcome
		local hp = (out.run :: WheelRun.Run).hp
		expect(math.abs(hp[1] - 0.9) < 1e-9).toBeTruthy()
		expect(math.abs(hp[2] - 1) < 1e-9).toBeTruthy() -- (0.7 + 0.4 is more than whole)
		expect(hp[3]).toBe(1)
		expect(hp[4]).toBe(W.K.pick.RISE)
		expect(W.K.pick.HEAL).toBe(0.4)
		expect(W.K.pick.RISE).toBe(0.3)
		local low = WheelRun.finish(run, "won", WON, { 0.01, 0.2, 0.25, 0.3 }, 0) :: WheelRun.Outcome
		expect(math.abs((low.run :: WheelRun.Run).hp[1] - 0.41) < 1e-9).toBeTruthy()
	end)

	it("takes a missing share as a fallen animal", function()
		local run = at(1, 1, { 1, 1, 1 })
		local out = WheelRun.finish(run, "won", WON, { 0.5 }, 0) :: WheelRun.Outcome
		local hp = (out.run :: WheelRun.Run).hp
		expect(#hp).toBe(3)
		expect(hp[2]).toBe(W.K.pick.RISE)
		expect(hp[3]).toBe(W.K.pick.RISE)
	end)

	it("clears the region when level 10 is won, with ten levels' stars to settle, and no run left", function()
		local run = at(6, 10, { 0.5, 0.5, 0.5 }, { 3, 3, 2, 3, 1, 3, 3, 3, 2 })
		local out = WheelRun.finish(run, "won", WON, { 0.2, 0.4, 0.6 }, 0) :: WheelRun.Outcome
		expect(out.kind).toBe("cleared")
		expect(out.run).toBeNil()
		expect(#out.list).toBe(LEVELS)
		expect(table.concat(out.list, ",")).toBe("3,3,2,3,1,3,3,3,2,3")
		expect(out.stars).toBe(3)
	end)

	it("sends a loss back to level 1: the run is over", function()
		for level = 1, LEVELS - 1 do
			local run = at(3, level, { 1, 1, 1 })
			local out = WheelRun.finish(run, "lost", FEW, { 0, 0, 0 }, 0) :: WheelRun.Outcome
			expect(out.kind).toBe("lost")
			expect(out.run).toBeNil()
			expect(out.stars).toBe(0)
			expect(#out.list).toBe(0)
		end
	end)

	it("gives the boss one retry: the first loss on level 10 keeps it, rested, with the nine levels' stars", function()
		local run = at(4, 10, { 0.3, 0.8, 0.5 }, { 3, 2, 3, 3, 3, 1, 3, 2, 3 })
		run.at = 3
		local out = WheelRun.finish(run, "lost", FEW, { 0, 0, 0 }, 500) :: WheelRun.Outcome
		expect(out.kind).toBe("retry")
		expect(out.stars).toBe(0)
		local again = out.run :: WheelRun.Run
		expect(again.level).toBe(10)
		expect(again.retry).toBe(true)
		expect(again.at).toBe(500)
		expect(table.concat(again.hp, ",")).toBe("1,1,1") -- (the team is rested, not at the floor)
		expect(table.concat(again.stars, ",")).toBe("3,2,3,3,3,1,3,2,3")
		expect(table.concat(out.list, ",")).toBe("3,2,3,3,3,1,3,2,3")
		expect(run.retry).toBeNil() -- (the run it was given is as it was)
		-- losing the retry ends the run, and winning it clears the region with the nine levels' stars and its own
		local second = WheelRun.finish(again, "lost", FEW, { 0, 0, 0 }, 600) :: WheelRun.Outcome
		expect(second.kind).toBe("lost")
		expect(second.run).toBeNil()
		local won = WheelRun.finish(again, "won", FELL, { 1, 1, 1 }, 600) :: WheelRun.Outcome
		expect(won.kind).toBe("cleared")
		expect(table.concat(won.list, ",")).toBe("3,2,3,3,3,1,3,2,3,2")
	end)

	it("refuses a result that is not the rules' own", function()
		local run = make(1)
		for _, bad in { "", "draw", "WON", "over", "lose" } do
			expect(WheelRun.finish(run, bad, WON, { 1, 1, 1 }, 0)).toBeNil()
		end
	end)

	it("reads a fight's end off the rules' run: the shares, the verdict, and the round cap", function()
		local team, titan = WheelCampaign.reference(1)
		local lv = WheelRun.level(make(1, #team), team, titan) :: WheelRun.Level
		local rules: any = W.new(lv.fighters, 1, lv.opts)
		expect(WheelRun.verdict(rules)).toBeNil()
		for _, s in WheelRun.shares(rules) do
			expect(s).toBe(1)
		end
		rules.me[1].hp, rules.me[2].down, rules.me[2].hp = 1, true, 0
		local shares = WheelRun.shares(rules)
		expect(shares[1]).toBe(1 / rules.me[1].maxHp)
		expect(shares[2]).toBe(0)
		expect(shares[3]).toBe(1)
		rules.me[3].down = true -- (a fallen animal counts for nothing, whatever its health reads)
		expect(WheelRun.shares(rules)[3]).toBe(0)
		rules.me[3].down = false
		rules.round = WheelRun.ROUND_CAP
		expect(WheelRun.verdict(rules)).toBeNil()
		rules.round = WheelRun.ROUND_CAP + 1
		expect(WheelRun.verdict(rules)).toBe("lost")
		rules.phase, rules.result = "over", "won"
		expect(WheelRun.verdict(rules)).toBe("won") -- (a fight that is over says what it was)
		rules.phase, rules.result, rules.round = "over", "lost", 2
		expect(WheelRun.verdict(rules)).toBe("lost")
	end)
end)

describe("WheelRun the clocks", function()
	it("holds the card campaign's numbers while it is there: the floor, the hour and the turn", function()
		expect(WheelRun.FLOOR).toBe(RumbleRules.FLOOR)
		expect(WheelRun.RUN_SECONDS).toBe(StationProgress.RUN_SECONDS)
		expect(WheelRun.TURN_SECONDS).toBe(RumbleRules.TURN_SECONDS)
		expect(WheelRun.FLOOR).toBe(0.25)
		expect(WheelRun.RUN_SECONDS).toBe(3600)
		expect(WheelRun.TURN_SECONDS).toBe(120)
		expect(WheelRun.ROUND_CAP).toBe(12)
		expect(WheelRun.MAX_ANIMALS).toBe(4)
	end)

	it("lets a person take the turn and the client's play-out before the server calls it late", function()
		expect(WheelRun.TURN).toBe(180)
		expect(WheelRun.late(100, 100)).toBe(false)
		expect(WheelRun.late(100, 100 + 180)).toBe(false)
		expect(WheelRun.late(100, 100 + 180.01)).toBe(true)
		expect(WheelRun.late(100, 100 + 1000)).toBe(true)
	end)
end)

-- The bots' own dice (the rules' Rng is never touched).
local function dice(seed: number): () -> number
	local x = seed * 7919 + 1
	return function()
		x = (x * 48271) % 2147483647
		return x / 2147483647
	end
end

-- One level fought by a bot of `policy`, as the host does: the rules' run from the level's fighters, seed and sizing,
-- every input the bot gives taken, until it is over or capped. Returns the verdict and the rules' run.
local function fight(lv: WheelRun.Level, seed: number, policy: any): (string, any)
	local rules: any = W.new(lv.fighters, seed, lv.opts)
	assert(rules, "a level makes a run")
	local rnd = dice(seed)
	local verdict = WheelRun.verdict(rules)
	for _ = 1, 20000 do
		if verdict ~= nil then
			break
		end
		local ok = W.apply(rules, WheelShow.bot(rules, policy, rnd))
		assert(ok, "the bot's input was refused")
		verdict = WheelRun.verdict(rules)
	end
	return verdict or "lost", rules
end

-- A region walked by `policy` from level 1 until it is cleared or lost: the outcome of the last fight, and the levels
-- fought.
local function walk(
	stage: number,
	policy: any,
	seed: number,
	need: number?,
	reels: ReelCards.Owned?
): (WheelRun.Outcome, number, { WheelRun.Run })
	local team, titan = WheelCampaign.reference(stage, need)
	local run = WheelRun.new(stage, #team, 0) :: WheelRun.Run
	local fought, seen = 0, {}
	while true do
		local lv = WheelRun.level(run, team, titan, reels) :: WheelRun.Level
		table.insert(seen, run)
		fought += 1
		assert(fought <= LEVELS + 1, "a walk is ten levels and at most the boss's retry")
		local verdict, rules = fight(lv, seed * 100 + fought, policy)
		local out = WheelRun.finish(run, verdict, rules.stats, WheelRun.shares(rules), fought) :: WheelRun.Outcome
		if out.run == nil then
			return out, fought, seen
		end
		run = out.run
	end
end

describe("WheelRun regions walked by bots with the real rules", function()
	it("is cleared by a perfect player: ten levels, ten levels' stars, health carried and healed on the way", function()
		for _, stage in { 1, 4, 10 } do
			for seed = 1, 2 do
				local out, fought, seen = walk(stage, { hit = 1, aim = 1 }, seed)
				expect(out.kind).toBe("cleared")
				expect(fought).toBe(LEVELS)
				expect(#out.list).toBe(LEVELS)
				for _, s in out.list do
					expect(s >= 1 and s <= 3).toBeTruthy()
				end
				for i, run in seen do
					expect(run.level).toBe(i)
					expect(#run.stars).toBe(i - 1)
				end
			end
		end
	end)

	it("walks a region with each card worn by every animal: the rules take every input, to a verdict (P11d)", function()
		-- (a stock of four of one card: `fit` hands the best in stock to each animal in turn, so with 99 of everything
		-- every animal would wear amp3 and the other thirteen would never be played)
		for _, id in ReelCards.ORDER do
			local stock: ReelCards.Owned = { [id] = 4 }
			for _, stage in { 1, 6 } do
				local team, titan = WheelCampaign.reference(stage)
				for _, f in (WheelRun.level(make(stage, #team), team, titan, stock) :: WheelRun.Level).fighters do
					local bot = f.bot :: { string }
					expect(#bot).toBe(10)
					expect(bot[10]).toBe(id)
				end
				local out, fought = walk(stage, { hit = 1, aim = 1 }, 3, nil, stock)
				expect(out.kind == "cleared" or out.kind == "lost").toBeTruthy()
				expect(fought >= 1 and fought <= LEVELS + 1).toBeTruthy()
			end
		end
	end)

	it("is still cleared by a perfect player with the best cards worn, as it is without (P11d)", function()
		local stock: ReelCards.Owned = { amp3 = 4, dbl = 4, half = 4, clutch = 4 }
		for _, stage in { 1, 5, 10 } do
			local out, fought, seen = walk(stage, { hit = 1, aim = 1 }, 3, nil, stock)
			expect(out.kind).toBe("cleared")
			expect(fought).toBe(LEVELS)
			expect(#seen).toBe(LEVELS)
		end
	end)

	it("carries hurt animals from one level to the next, never under a quarter of them and never over whole", function()
		local team, titan = WheelCampaign.reference(5)
		local base = WheelShow.fighters(team, titan)
		local hurt = 0
		for seed = 1, 12 do
			local run = WheelRun.new(5, #team, 0) :: WheelRun.Run
			for level = 1, 5 do
				local lv = WheelRun.level(run, team, titan) :: WheelRun.Level
				for i, f in lv.fighters do
					expect(f.have :: number >= math.ceil(base[i].hp * 0.25)).toBeTruthy()
					expect(f.have :: number <= base[i].hp).toBeTruthy()
					hurt += if (f.have :: number) < base[i].hp then 1 else 0
				end
				local verdict, rules = fight(lv, seed * 10 + level, { hit = 0.7, aim = 0.7 })
				local out =
					WheelRun.finish(run, verdict, rules.stats, WheelRun.shares(rules), level) :: WheelRun.Outcome
				if out.run == nil then
					break
				end
				run = out.run
			end
		end
		expect(hurt > 0).toBeTruthy() -- (it does carry: a good player's team is not whole at every level's start)
	end)

	it("is lost by a player who lands nothing: the walk ends in a loss and no run is left", function()
		for _, stage in { 3, 8 } do
			local out, fought = walk(stage, { hit = 0, aim = 0 }, 1)
			expect(out.kind).toBe("lost")
			expect(out.run).toBeNil()
			expect(fought <= LEVELS).toBeTruthy()
		end
	end)

	it(
		"is cleared on about every other walk by a good player, as the sizes were fitted to (seeds the fit did not use)",
		function()
			expect(WheelCampaign.TARGET.clear).toBe(0.5)
			for stage = 1, REGIONS do
				local cleared, runs = 0, 40
				for seed = 1, runs do
					local out = walk(stage, { hit = 0.7, aim = 0.7 }, 5000 + seed)
					if out.kind == "cleared" then
						cleared += 1
						expect(#out.list).toBe(LEVELS)
					end
				end
				expect(cleared / runs >= 0.3 and cleared / runs <= 0.72).toBeTruthy()
			end
		end
	)

	it("is cleared by a middling player almost never, and by a perfect one always, in every region", function()
		for stage = 1, REGIONS do
			local mid, perfect = 0, 0
			for seed = 1, 20 do
				mid += if walk(stage, { hit = 0.4, aim = 0.4 }, 7000 + seed).kind == "cleared" then 1 else 0
			end
			for seed = 1, 3 do
				perfect += if walk(stage, { hit = 1, aim = 1 }, 7000 + seed).kind == "cleared" then 1 else 0
			end
			expect(mid <= 2).toBeTruthy()
			expect(perfect).toBe(3)
		end
	end)

	it(
		"asks for the animal level of the region: a team far under it cannot clear it, one far over it nearly always does",
		function()
			for _, stage in { 5, 10 } do
				local under, over = 0, 0
				for seed = 1, 16 do
					under += if walk(stage, { hit = 0.7, aim = 0.7 }, 9000 + seed, 0).kind == "cleared" then 1 else 0
					over += if walk(stage, { hit = 0.7, aim = 0.7 }, 9000 + seed, 70).kind == "cleared" then 1 else 0
				end
				expect(under <= 1).toBeTruthy()
				expect(over >= 12).toBeTruthy()
			end
		end
	)
end)
