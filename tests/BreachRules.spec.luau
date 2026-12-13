--!strict
local T = require("./framework")
local BreachRules = require("../src/shared/BreachRules")
local StationConfig = require("../src/shared/StationConfig")
local StationRules = require("../src/shared/StationRules")

local describe, it, expect = T.describe, T.it, T.expect

-- An elephant Titan (or variant `v`) trained `seconds` at every station.
local function titan(v: string?, seconds: number?): StationRules.Owned
	local a: StationRules.Owned =
		{ s = "elephant", v = v, stats = StationRules.versionStats("elephant", v) :: StationConfig.Stats }
	for _, st in StationConfig.STATIONS do
		a = StationRules.train(a, st.id, seconds or 3600)
	end
	return a
end

local function titans(n: number): { StationRules.Owned }
	local out = {}
	for _ = 1, n do
		table.insert(out, titan())
	end
	return out
end

-- Fight to the end, every player tapping `clicks` times a second (sent four times a second).
local function play(fight: BreachRules.Fight, clicks: number): BreachRules.Fight
	local t = 0
	while fight.over == nil and t < 1000 do
		t += 0.25
		BreachRules.advance(fight, t)
		for i in fight.titans do
			if clicks > 0 and (t * clicks) % 1 < 0.25 * clicks then
				BreachRules.strike(fight, i, math.max(1, math.floor(clicks / 4)))
			end
		end
	end
	return fight
end

describe("BreachRules: when it comes", function()
	it("comes on the next hour by the UTC clock, the countdown WARN before it", function()
		local hour = 1796000400 -- an exact hour
		expect(hour % 3600).toBe(0)
		expect(BreachRules.nextAt(hour - 1)).toBe(hour)
		expect(BreachRules.nextAt(hour)).toBe(hour + 3600)
		expect(BreachRules.nextAt(hour + 1799)).toBe(hour + 3600)
		expect(BreachRules.WARN).toBe(300)
		expect(BreachRules.MIN_TITANS).toBe(1) -- nobody in the hub: it does not come
	end)

	it("keeps each boss as data: the Hydra is one entry", function()
		local hydra = BreachRules.boss("hydra")
		expect(hydra and hydra.asset).toBe("boss_hydra_forge")
		expect(BreachRules.boss("nothing")).toBeNil()
		expect(BreachRules.start(titans(1), "nothing").boss.id).toBe("hydra")
	end)
end)

describe("BreachRules: its health", function()
	it("grows with the Titans that join", function()
		local one, two, twelve =
			BreachRules.health(titans(1)), BreachRules.health(titans(2)), BreachRules.health(titans(12))
		expect(two > one).toBe(true)
		expect(twelve > two * 5).toBe(true)
		expect(BreachRules.health({ titan("frost_elephant", 1e7) }) > one * 10).toBe(true)
		expect(BreachRules.health({}) >= BreachRules.MIN_HEALTH).toBe(true)
	end)

	it("falls to a pair and to a full lobby in about two minutes when they tap", function()
		for _, n in { 2, 9 } do -- a full lobby is LobbyRules.PLAYERS (decision 0156)
			local fight = play(BreachRules.start(titans(n)), BreachRules.EXPECT_CLICKS)
			expect(fight.over).toBe("won")
			expect(math.abs(fight.t - BreachRules.TARGET) < 10).toBe(true)
		end
	end)

	it("goes faster the more they tap, and leaves unbeaten at LEAVES when nobody taps", function()
		local fast = play(BreachRules.start(titans(6)), 6)
		expect(fast.over).toBe("won")
		expect(fast.t < 100).toBe(true)
		local idle = play(BreachRules.start(titans(6)), 0)
		expect(idle.over).toBe("left")
		expect(idle.t).toBe(BreachRules.LEAVES)
		expect(idle.hp > 0).toBe(true)
	end)

	it("is the same fight for the same Titans and taps", function()
		local a, b = play(BreachRules.start(titans(3)), 2), play(BreachRules.start(titans(3)), 2)
		expect(#a.log).toBe(#b.log)
		expect(a.t).toBe(b.t)
	end)
end)

describe("BreachRules: the fight", function()
	it("bites round the line, breathes on everyone, and a Titan knocked out gets back up", function()
		local fight = BreachRules.start(titans(3), "hydra", 1e9)
		BreachRules.advance(fight, 60)
		local bites, breaths, downs = {}, 0, 0
		for _, e in fight.log do
			if e.side == 2 and e.power then
				breaths += 1
			elseif e.side == 2 then
				table.insert(bites, e.tslot)
				downs += if e.hp == 0 then 1 else 0
			end
		end
		expect(bites[1]).toBe(1)
		expect(bites[2]).toBe(2)
		expect(bites[3]).toBe(3)
		expect(breaths > 0).toBe(true)
		expect(downs > 0).toBe(true)
		for i in fight.titans do -- everyone still attacks after the first minute
			local late = false
			for _, e in fight.log do
				late = late or (e.side == 1 and e.slot == i and e.t > 45)
			end
			expect(late).toBe(true)
		end
	end)

	it("believes taps only as far as the clock allows", function()
		local fight = BreachRules.start(titans(1), "hydra", 1e9)
		BreachRules.advance(fight, 0.5)
		local first = BreachRules.strike(fight, 1, 100)
		expect(first <= 13).toBe(true) -- at most a second saved up
		expect(BreachRules.strike(fight, 1, 100)).toBe(0) -- nothing more at the same moment
		BreachRules.advance(fight, 1.5)
		expect(BreachRules.strike(fight, 1, 100)).toBe(12)
		expect(BreachRules.strike(fight, 9, 5)).toBe(0) -- no such player
	end)
end)

describe("BreachRules: results and rewards", function()
	it("counts each player's damage, who helped and the top three", function()
		local team = titans(5)
		team[4] = titan("frost_elephant", 1e7)
		local fight = play(BreachRules.start(team), 2)
		local r = BreachRules.results(fight)
		expect(r.top[1]).toBe(4)
		expect(#r.top).toBe(3)
		local sum = 0
		for i, d in r.dealt do
			sum += d
			expect(r.helped[i]).toBe(true)
		end
		expect(sum >= fight.maxHp).toBe(true)
	end)

	it("leaves out a player under the helper floor", function()
		local fight = BreachRules.start(titans(2), "hydra", 1e6)
		BreachRules.advance(fight, 5) -- a few blows: far under HELPER_PCT of a million
		fight.over = "left"
		local r = BreachRules.results(fight)
		expect(r.helped[1]).toBe(false)
		expect(#r.top).toBe(0)
	end)

	it("gives every helper the chest, the top three more when it was beaten", function()
		local chest = BreachRules.prize(nil, true, BreachRules.EGG_PPM)
		expect(chest.pays).toBe(BreachRules.CHEST.pays)
		expect(chest.samples).toBe(BreachRules.CHEST.samples)
		expect(chest.egg).toBeNil()
		local lucky = BreachRules.prize(nil, true, BreachRules.EGG_PPM - 1)
		expect(lucky.egg).toBe("below") -- the egg below the best, never the best (QA sweep, ECO-4)
		expect(lucky.eggs).toBe(1)
		local first = BreachRules.prize(1, true, BreachRules.EGG_PPM - 1)
		expect(first.pays).toBe(BreachRules.CHEST.pays + BreachRules.TOP[1].pays)
		expect(`{first.egg} {first.eggs}`).toBe("below 2")
		local unbeaten = BreachRules.prize(1, false, 999999)
		expect(unbeaten.pays).toBe(BreachRules.CHEST.pays)
		expect(unbeaten.egg).toBeNil()
	end)
end)
