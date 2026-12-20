--!strict
-- WheelShow (decision 0199, P5): the fighters a team makes at v5's numbers, the bot's whole runs, a beat for every
-- event, and the screen's display copy of health, down and power staying equal to the run it follows.
local T = require("./framework")
local W = require("../src/shared/WheelDuelRules")
local WheelShow = require("../src/shared/WheelShow")
local StationConfig = require("../src/shared/StationConfig")

local describe, it, expect = T.describe, T.it, T.expect

local function dice(seed: number): () -> number
	local x = seed * 7919 + 1
	return function()
		x = (x * 48271) % 2147483647
		return x / 2147483647
	end
end

-- The first species of a role, as an animal the team can hold.
local function owned(role: string): any
	for _, sp in StationConfig.SPECIES do
		if sp.role == role then
			return { s = sp.id }
		end
	end
	error(`no species of role {role}`)
end

local function team(roles: { string }): { any }
	local out = {}
	for _, r in roles do
		table.insert(out, owned(r))
	end
	return out
end

local FOE_IDS = { "shadow_knight", "shadow_archer", "heavy_knight" }
local function foes(n: number, boss: boolean): { { id: string, boss: boolean? } }
	local out = {}
	for i = 1, n do
		table.insert(out, { id = FOE_IDS[i], boss = if boss and i == 1 then true else nil })
	end
	return out
end

-- A run of a sheet and the bot playing it to the end, with every batch of events handed to `each` (the opening first).
local function play(
	sheet: WheelShow.Sheet,
	seed: number,
	policy: WheelShow.Policy,
	each: (run: any, batch: { any }) -> ()
)
	local run = W.new(sheet.fighters, seed, { fights = { sheet.fight } })
	assert(run, "the sheet must make a run")
	local rnd = dice(seed)
	each(run, run.opening)
	for _ = 1, 5000 do
		if run.phase == "over" or run.round > 60 then
			return
		end
		local ok, ev = W.apply(run, WheelShow.bot(run, policy, rnd))
		assert(ok, "the bot's input was refused")
		each(run, ev)
	end
	error("a run does not end")
end

local POLICIES: { WheelShow.Policy } = { { hit = 1, aim = 1 }, { hit = 0.7, aim = 0.5 }, { hit = 0.3, aim = 0.2 } }

describe("WheelShow.setup", function()
	it("makes a run of one to four animals against one to three foes, with or without a boss", function()
		local roles = { "attack", "defense", "utility", "titan" }
		for n = 1, 4 do
			local mine = {}
			for i = 1, n do
				mine[i] = roles[i]
			end
			for f = 1, 3 do
				for _, boss in { false, true } do
					local sheet = WheelShow.setup(team(mine), if n == 4 then 4 else nil, foes(f, boss))
					expect(#sheet.fighters).toBe(n)
					local run, why = W.new(sheet.fighters, 1, { fights = { sheet.fight } })
					expect(run ~= nil).toBeTruthy()
					expect(why).toBeNil()
					expect(#run.foe).toBe(f)
				end
			end
		end
	end)

	it("gives v5's health by class and counts a Titan as an attacker", function()
		local sheet = WheelShow.setup(team({ "attack", "defense", "utility", "titan" }), 4, foes(1, false))
		local classes, hp = {}, {}
		for i, f in sheet.fighters do
			classes[i], hp[i] = f.class, f.hp
		end
		expect(table.concat(classes, ",")).toBe("attack,defense,utility,attack")
		expect(table.concat(hp, ",")).toBe("100,140,90,100")
	end)

	it("lets two attackers differ, as v5's do", function()
		local sheet = WheelShow.setup(team({ "attack", "attack", "attack" }), nil, foes(1, false))
		expect(sheet.fighters[1].kit).toBe("tiger")
		expect(sheet.fighters[2].kit).toBe("wolf")
		expect(sheet.fighters[3].kit).toBe("tiger")
	end)

	it("takes the outer ring's grunts, or the captain's fight for a boss", function()
		local ring = WheelShow.setup(team({ "attack" }), nil, foes(3, false))
		expect(ring.fight.name).toBe(W.DEFAULT_FIGHTS[1].name)
		expect(ring.fight.index).toBe(0)
		for _, f in ring.fight.foes do
			expect(f.hp).toBe(60)
		end
		local cap = WheelShow.setup(team({ "attack" }), nil, foes(3, true))
		expect(cap.fight.name).toBe(W.DEFAULT_FIGHTS[3].name)
		expect(cap.fight.index).toBe(2)
		expect(table.concat(cap.fight.top, ",")).toBe(table.concat(W.DEFAULT_FIGHTS[3].top, ","))
		expect(cap.fight.foes[1].hp).toBe(260)
		expect(cap.fight.foes[1].boss).toBe(true)
		expect(cap.fight.foes[2].hp).toBe(90)
		expect(cap.fight.foes[1].name).toBe("Shadow Knight")
	end)

	it("copies the fight's reels, so one run can not change the next", function()
		local a = WheelShow.setup(team({ "attack" }), nil, foes(1, false))
		table.insert(a.fight.top, "swipe")
		expect(#a.fight.top).toBe(#W.DEFAULT_FIGHTS[1].top + 1)
		local b = WheelShow.setup(team({ "attack" }), nil, foes(1, false))
		expect(#b.fight.top).toBe(#W.DEFAULT_FIGHTS[1].top)
	end)
end)

describe("WheelShow.gap", function()
	it("has a beat for every event a played run emits", function()
		local seen: { [string]: boolean } = {}
		for seed = 1, 12 do
			for _, boss in { false, true } do
				local sheet =
					WheelShow.setup(team({ "attack", "defense", "utility", "titan" }), 4, foes(1 + seed % 3, boss))
				play(sheet, seed, POLICIES[1 + seed % 3], function(_, batch)
					for _, e in batch do
						seen[e.t] = true
						expect(WheelShow.GAP[e.t] ~= nil).toBeTruthy()
						local g = WheelShow.gap(e)
						expect(g >= 0 and g < 10).toBeTruthy()
					end
				end)
			end
		end
		expect(seen.act).toBe(true)
		expect(seen.parryResult).toBe(true)
		expect(seen.grade).toBe(true)
	end)

	it("holds a QTE for its beats", function()
		local one = WheelShow.gap({ t = "qteStart", spec = { n = 1 } })
		local three = WheelShow.gap({ t = "qteStart", spec = { n = 3 } })
		expect(three > one).toBeTruthy()
	end)

	it("labels a move, a card and a special by name, and an unknown id as itself", function()
		expect(WheelShow.label("swipe")).toBe(W.MOVES.swipe.name)
		expect(WheelShow.label("dbl")).toBe(W.CARDS.dbl.name)
		expect(WheelShow.label("tiger3")).toBe(W.SPECIALS.tiger3.name)
		expect(WheelShow.label("nothing")).toBe("nothing")
	end)
end)

describe("WheelShow.shown", function()
	it("equals the run at the end of every batch, so a screen can draw from it", function()
		local runs = 0
		for seed = 1, 20 do
			for _, boss in { false, true } do
				local sheet =
					WheelShow.setup(team({ "attack", "defense", "utility", "titan" }), 4, foes(1 + seed % 3, boss))
				local shown: WheelShow.Shown? = nil
				play(sheet, seed, POLICIES[1 + seed % 3], function(run, batch)
					if shown == nil then
						shown = WheelShow.shown(run) -- (the opening changes no health: the run is as new)
					end
					local s = shown :: WheelShow.Shown
					for _, e in batch do
						WheelShow.apply(s, e)
					end
					for side, list in { me = run.me, foe = run.foe } do
						for i, u in list do
							local got = (s :: any)[side][i]
							expect(got.hp).toBe(u.hp)
							expect(got.down).toBe(u.down == true)
						end
					end
					for i, u in run.me do
						expect(s.me[i].pw).toBe(u.pw)
					end
				end)
				runs += 1
			end
		end
		expect(runs).toBe(40)
	end)
end)

describe("WheelShow.shown across fights", function()
	it("starts the foes and the power over with each new fight", function()
		local fights = 0
		for seed = 1, 8 do
			local run = W.new(W.DEFAULT_TEAM, seed) -- (v5's three default fights)
			assert(run, "the default team must make a run")
			local rnd = dice(seed)
			local shown = WheelShow.shown(run)
			local function check(batch: { any })
				for _, e in batch do
					if e.t == "fightStart" then
						fights += 1
					end
					WheelShow.apply(shown, e)
				end
				expect(#shown.foe).toBe(#run.foe)
				for j, u in run.foe do
					expect(shown.foe[j].hp).toBe(u.hp)
					expect(shown.foe[j].down).toBe(u.down == true)
				end
				for i, u in run.me do
					expect(shown.me[i].hp).toBe(u.hp)
					expect(shown.me[i].pw).toBe(u.pw)
				end
			end
			check(run.opening)
			for _ = 1, 5000 do
				if run.phase == "over" or run.round > 60 then
					break
				end
				local ok, ev = W.apply(run, WheelShow.bot(run, POLICIES[1 + seed % 3], rnd))
				assert(ok, "the bot's input was refused")
				check(ev)
			end
		end
		expect(fights > 8).toBeTruthy() -- (some run won its first fight)
	end)
end)

describe("the act event", function()
	it("names each unit that plays, in the order it did its QTE", function()
		local acts = 0
		for seed = 1, 20 do
			local sheet = WheelShow.setup(team({ "attack", "defense", "utility", "titan" }), 4, foes(3, seed % 2 == 0))
			local graded: { number } = {}
			local at = 0
			play(sheet, seed, POLICIES[1 + seed % 3], function(run, batch)
				for _, e in batch do
					if e.t == "roundStart" then
						graded, at = {}, 0
					elseif e.t == "grade" then
						table.insert(graded, e.unit)
					elseif e.t == "act" then
						at += 1
						acts += 1
						expect(e.unit).toBe(graded[at])
						expect(e.unit >= 1 and e.unit <= #run.me).toBeTruthy()
						expect(W.MOVES[e.id] ~= nil or W.SPECIALS[e.id] ~= nil).toBeTruthy()
					end
				end
			end)
		end
		expect(acts > 50).toBeTruthy()
	end)
end)
