--!strict
local T = require("./framework")
local RumbleRules = require("../src/shared/RumbleRules")
local StationProgress = require("../src/shared/StationProgress")
local WheelDuelRules = require("../src/shared/WheelDuelRules")

local describe, it, expect = T.describe, T.it, T.expect
type Duel = WheelDuelRules.Duel

-- The browser sample's team: a Lion, a Rhino and a Flamingo, and an Elephant as the Titan, all at `level`.
local function team(level: number?): ({ any }, any)
	local p = StationProgress.defaults(0)
	for _, s in { "lion", "rhino", "flamingo", "elephant" } do
		StationProgress.give(p, s, nil, level or 1)
	end
	return { p.animals[1], p.animals[2], p.animals[3] }, p.animals[4]
end
local function duel(squad: number?, seed: number?): Duel
	local t, titan = team()
	local d = WheelDuelRules.new(t, titan, squad or 1, seed or 7) :: Duel
	WheelDuelRules.startRound(d)
	return d
end
-- Lands every reel by card id.
local function land(d: Duel, tops: { string }, bots: { string })
	for u, f in d.me do
		d.land[u] = { top = table.find(f.top, tops[u]), bot = table.find(f.bot, bots[u]) }
	end
	d.match = WheelDuelRules.matchOf(d)
end
local TOPS = { "attack_1", "defense_1", "utility_1", "titan_1" }

-- A whole duel by a bot that presses with `odds` (perfect, great, good, the rest a miss) and stops `sigma` cards
-- off its aim. Returns whether it won.
local function play(seed: number, squad: number, odds: { number }, sigma: number, parry: boolean): boolean
	local t, titan = team()
	local d = WheelDuelRules.new(t, titan, squad, seed) :: Duel
	local r = seed * 7919
	local function grade(): string
		r = (r * 48271) % 2147483647
		local x = r / 2147483647
		return if x < odds[1]
			then "perfect"
			elseif x < odds[1] + odds[2] then "great"
			elseif x < odds[1] + odds[2] + odds[3] then "good"
			else "miss"
	end
	while true do
		WheelDuelRules.startRound(d)
		for _, p in WheelDuelRules.pending(d) do
			WheelDuelRules.botStop(d, p[1], p[2], sigma)
		end
		WheelDuelRules.botNudge(d)
		for _, u in WheelDuelRules.alive(d.me) do
			WheelDuelRules.attack(d, u, grade())
		end
		WheelDuelRules.chainEnd(d)
		if not WheelDuelRules.over(d) then
			for j in d.foe do
				local g = if WheelDuelRules.needsParry(d, j) then (if parry then grade() else "miss") else nil
				WheelDuelRules.foeAct(d, j, g)
			end
			WheelDuelRules.endRound(d)
		end
		if WheelDuelRules.over(d, true) then
			return d.won == true
		end
	end
end
local SHARP, AVERAGE, WEAK = { 0.6, 0.35, 0.05 }, { 0.25, 0.35, 0.3 }, { 0.05, 0.15, 0.55 }
local function rate(squad: number, odds: { number }, sigma: number, parry: boolean): number
	local won = 0
	for seed = 1, 200 do
		won += if play(seed, squad, odds, sigma, parry) then 1 else 0
	end
	return won / 2
end

describe("WheelDuelRules", function()
	it("gives every fighter a full reel pair, and every card on a reel exists", function()
		local d = duel()
		expect(#d.me).toBe(4)
		expect(d.me[4].role).toBe("titan")
		for _, f in d.me do
			expect(#f.top).toBe(WheelDuelRules.N)
			expect(#f.bot).toBe(WheelDuelRules.N)
			for _, id in f.top do
				expect(WheelDuelRules.CARD[id] ~= nil).toBeTruthy()
			end
			for _, id in f.bot do
				local c = WheelDuelRules.CARD[id]
				expect(c ~= nil and (c.role == nil or c.role == f.role)).toBeTruthy()
			end
		end
		expect(WheelDuelRules.new({}, nil, 1, 1)).toBeNil()
	end)

	it("sizes the Legion to the team: a stronger team meets a stronger squad", function()
		local t1, ti1 = team(1)
		local t2, ti2 = team(30)
		local a = WheelDuelRules.new(t1, ti1, 1, 1) :: Duel
		local b = WheelDuelRules.new(t2, ti2, 1, 1) :: Duel
		expect(b.foe[1].maxHp > a.foe[1].maxHp).toBeTruthy()
		expect(b.foe[1].atk > a.foe[1].atk).toBeTruthy()
	end)

	it("stops every reel in a row, each on a card near where it was stopped", function()
		local d = duel()
		expect(#WheelDuelRules.pending(d)).toBe(8)
		local first = WheelDuelRules.pending(d)[1]
		expect(first[1]).toBe(1)
		expect(first[2]).toBe("top")
		local k = WheelDuelRules.stop(d, 1, "top", 2.5) -- the middle of the third card
		expect(k >= 2 and k <= 4).toBeTruthy()
		expect(WheelDuelRules.pending(d)[1][2]).toBe("bot")
		expect(WheelDuelRules.stop(d, 2, "top", 5.9) <= WheelDuelRules.N).toBeTruthy() -- it wraps
	end)

	it("pays the power row like a slot line, a Wild matching any symbol and a Fumble none", function()
		local d = duel()
		land(d, TOPS, { "fumble", "fumble", "fumble", "fumble" })
		expect(d.match.n).toBe(0)
		land(d, TOPS, { "strike", "strike", "fumble", "fumble" })
		expect(d.match.n).toBe(2)
		expect(d.match.mult).toBe(WheelDuelRules.K.PAIR)
		land(d, TOPS, { "strike", "strike", "strike", "fumble" })
		expect(d.match.mult).toBe(WheelDuelRules.K.TRIPLE)
		land(d, TOPS, { "strike", "strike", "strike", "strike" })
		expect(d.match.mult).toBe(WheelDuelRules.K.JACK)
		d.me[4].bot[1] = "wild"
		land(d, TOPS, { "finisher", "guard", "wind", "wild" })
		expect(d.match.n).toBe(2)
		expect(table.find(d.match.who, 4) ~= nil).toBeTruthy()
	end)

	it(
		"adds a link for each press that is not a Miss, breaks the chain on a Miss, and needs no press for a Fumble",
		function()
			local d = duel()
			for _, f in d.foe do
				f.hp, f.maxHp, f.role = 1e6, 1e6, "titan"
			end
			land(d, TOPS, { "strike", "fumble", "strike", "fumble" })
			d.match = { n = 0, who = {}, mult = 1 }
			local function hit(ev: { WheelDuelRules.Event }): number
				return (ev[1] :: any).amount
			end
			local lion, rhino = d.me[1].atk, d.me[2].atk
			expect(hit(WheelDuelRules.attack(d, 1, "perfect"))).toBe(math.floor(lion * 1.35 + 0.5))
			expect(d.links).toBe(1)
			expect(hit(WheelDuelRules.attack(d, 2, nil))).toBe(math.floor(rhino * 0.6 * 1.1 + 0.5))
			expect(d.links).toBe(1) -- a Fumble neither adds nor breaks
			WheelDuelRules.attack(d, 3, "miss")
			expect(d.links).toBe(0)
			expect(d.stats.fumbles).toBe(1)
		end
	)

	it("nudges a reel one card for a token, and a clean chain earns one back", function()
		local d = duel()
		land(d, TOPS, { "strike", "strike", "strike", "strike" })
		local k = d.land[1].bot :: number
		expect(WheelDuelRules.nudge(d, 1, "bot", 1)).toBeTruthy()
		expect(d.land[1].bot).toBe(WheelDuelRules.wrap(k + 1))
		expect(d.nudges).toBe(WheelDuelRules.K.NUDGES - 1)
		expect(d.match.n < 4).toBeTruthy()
		WheelDuelRules.nudge(d, 1, "bot", -1)
		expect(d.match.n).toBe(4)
		expect(WheelDuelRules.nudge(d, 1, "bot", 1)).toBeFalsy() -- none left
		for _, u in WheelDuelRules.alive(d.me) do
			WheelDuelRules.attack(d, u, "great")
		end
		local jackpot, nudge = false, false
		for _, e in WheelDuelRules.chainEnd(d) do
			jackpot = jackpot or e.t == "jackpot"
			nudge = nudge or e.t == "nudge"
		end
		expect(jackpot).toBeTruthy()
		expect(nudge).toBeTruthy()
		expect(d.nudges).toBe(1)
	end)

	it("cuts a parried power attack, skips a stunned foe's turn and sends hits to a taunting animal", function()
		local d = duel()
		d.intent[1] = { kind = "power", target = 1 }
		d.me[1].maxHp = 1e6 -- (so neither hit is cut short by its health)
		d.me[1].hp = 1e6
		local hp = d.me[1].hp
		WheelDuelRules.foeAct(d, 1, "perfect")
		local parried = hp - d.me[1].hp
		d.me[1].hp = hp
		WheelDuelRules.foeAct(d, 1, "miss")
		expect(hp - d.me[1].hp > parried * 4).toBeTruthy()
		d.me[1].hp = hp
		d.foe[1].stun = true
		WheelDuelRules.foeAct(d, 1, "miss")
		expect(d.me[1].hp).toBe(hp)
		d.taunt = 2
		expect(WheelDuelRules.aimOf(d, 1)).toBe(2)
		expect(RumbleRules.LET.perfect < RumbleRules.LET.miss).toBeTruthy()
	end)

	it("climbs from Scouts to Warband, and skill, aim and the parry all count", function()
		local sharp, average, weak = rate(1, SHARP, 0.3, true), rate(1, AVERAGE, 0.55, true), rate(1, WEAK, 0.9, true)
		local blind, noParry = rate(1, AVERAGE, 9, true), rate(1, AVERAGE, 0.55, false)
		local vanguard, warband, sharpWar =
			rate(2, AVERAGE, 0.55, true), rate(3, AVERAGE, 0.55, true), rate(3, SHARP, 0.3, true)
		print(
			`WheelDuel Scouts: sharp {sharp}, average {average}, weak {weak}, blind {blind}, never parries {noParry}; average Vanguard {vanguard}, Warband {warband}; sharp Warband {sharpWar}`
		)
		expect(sharp >= 95 and average >= 90).toBeTruthy()
		expect(weak < average - 25).toBeTruthy()
		expect(blind < average - 10).toBeTruthy()
		expect(noParry < average - 20).toBeTruthy()
		expect(vanguard >= 65 and vanguard <= 95).toBeTruthy()
		expect(warband < vanguard - 10).toBeTruthy()
		expect(sharpWar >= 90).toBeTruthy()
	end)
end)
