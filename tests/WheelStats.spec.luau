--!strict
-- WheelStats (decision 0199, P8): each stat does its one visible thing in a Wheel Duel round, and an animal of the
-- reference stats plays at v5's own numbers.
local T = require("./framework")
local W = require("../src/shared/WheelDuelRules")
local WheelStats = require("../src/shared/WheelStats")
local WheelShow = require("../src/shared/WheelShow")
local RumbleData = require("../src/shared/RumbleData")
local StationConfig = require("../src/shared/StationConfig")

local describe, it, expect = T.describe, T.it, T.expect

local STATS = { "speed", "strength", "stamina", "mana", "health", "defence" }

-- An animal with these stats at level 0 (the rest zero), and any `extra` of an Owned.
local function animal(stats: { [string]: number }?, extra: { [string]: any }?): any
	local base = { speed = 0, strength = 0, stamina = 0, mana = 0, health = 0, defence = 0 }
	for k, v in stats or {} do
		base[k] = v
	end
	local a: { [string]: any } = { s = "jackal", stats = base }
	for k, v in extra or {} do
		a[k] = v
	end
	return a
end

-- The six stat levels, `levels` of them set and the rest 0.
local function trained(levels: { [string]: number }): { [string]: number }
	local out = { speed = 0, strength = 0, stamina = 0, mana = 0, health = 0, defence = 0 }
	for k, v in levels do
		out[k] = v
	end
	return out
end

local REF = { health = WheelStats.REF.health, strength = WheelStats.REF.strength }

describe("WheelStats", function()
	it("gives v5's own numbers to an animal of the reference stats, and to one with no stats at all", function()
		for _, n in { WheelStats.of({ s = "jackal" } :: any), WheelStats.of(animal(REF)) } do
			expect(n.hp).toBe(1)
			expect(n.power).toBe(1)
			expect(n.guard).toBe(0)
			expect(n.wide).toBe(1)
			expect(n.gain).toBe(1)
			expect(n.spare).toBe(false)
			expect(n.charge).toBe(0)
		end
	end)

	it("lets each stat move its own number and no other", function()
		local base = WheelStats.of(animal(REF))
		local moves = { health = "hp", strength = "power", defence = "guard", speed = "wide", mana = "gain" }
		for stat, field in moves do
			local more = WheelStats.of(animal({ health = REF.health, strength = REF.strength, [stat] = 80 }))
			for _, key in { "hp", "power", "guard", "wide", "gain" } do
				if key == field then
					expect((more :: any)[key] > (base :: any)[key]).toBeTruthy()
				else
					expect((more :: any)[key]).toBe((base :: any)[key])
				end
			end
			expect(more.spare).toBe(false)
			expect(more.charge).toBe(0)
		end
		-- stamina's one thing is the redraw, not a number: below its level it changes nothing
		local rested = WheelStats.of(animal(REF, { trained = trained({ stamina = 5 }) }))
		expect(rested.spare).toBe(false)
	end)

	it("takes health and strength by the wave fights' formulas, from the reference 45 and 25", function()
		expect(WheelStats.REF.health).toBe(45)
		expect(WheelStats.REF.strength).toBe(25)
		expect(WheelStats.SPARE_LEVEL).toBe(70)
		expect(WheelStats.BAR).toBe(3)
		local B = require("../src/shared/BattleRules")
		local a = WheelStats.of(animal({ health = 90, strength = 50 }))
		expect(math.abs(a.hp - (B.HP_BASE + B.HP_PER_HEALTH * 90) / (B.HP_BASE + B.HP_PER_HEALTH * REF.health)) < 1e-9).toBeTruthy()
		expect(
			math.abs(
				a.power - (B.DMG_BASE + B.DMG_PER_STRENGTH * 50) / (B.DMG_BASE + B.DMG_PER_STRENGTH * REF.strength)
			) < 1e-9
		).toBeTruthy()
		local small = WheelStats.of(animal({ health = 5, strength = 2 }))
		expect(small.hp > 0 and small.hp < 1).toBeTruthy()
		expect(small.power > 0 and small.power < 1).toBeTruthy()
	end)

	it("takes the card combat's curves for speed and mana: 100 of either is half way to the most", function()
		expect(WheelStats.of(animal({ speed = 100 })).wide).toBe(1.25)
		expect(WheelStats.of(animal({ mana = 100 })).gain).toBe(1.5)
		expect(WheelStats.of(animal({ speed = 300 })).wide).toBe(1.375)
		expect(WheelStats.of(animal({ mana = 300 })).gain).toBe(1.75)
	end)

	it("keeps guard, wide and gain inside what the rules take, however big the stat", function()
		local K = W.K
		expect(WheelStats.GUARD_MAX).toBe(K.stat.GUARD_MAX)
		expect(WheelStats.MAX_CHARGE).toBe(K.power.MAX)
		for _, v in { 0, 1, 50, 100, 1000, 1e6, 1e12 } do
			local n = WheelStats.of(animal({ defence = v, speed = v, mana = v, health = v, strength = v }))
			expect(n.guard >= 0 and n.guard <= K.stat.GUARD_MAX).toBeTruthy()
			expect(n.wide >= 1 and n.wide <= 1.5).toBeTruthy()
			expect(n.gain >= 1 and n.gain <= 2).toBeTruthy()
			expect(n.hp > 0 and n.hp == n.hp and n.hp < math.huge).toBeTruthy()
			expect(n.power > 0 and n.power == n.power and n.power < math.huge).toBeTruthy()
		end
		expect(WheelStats.of(animal({ defence = 100 })).guard).toBe(0.5) -- (100 defence halves a hit, as in a wave fight)
	end)

	it("gives the team a second redraw from the stamina level, and not a stat point sooner", function()
		expect(WheelStats.of(animal(REF, { trained = trained({ stamina = 69 }) })).spare).toBe(false)
		expect(WheelStats.of(animal(REF, { trained = trained({ stamina = 70 }) })).spare).toBe(true)
		expect(WheelStats.of(animal(REF, { trained = trained({ stamina = 140 }) })).spare).toBe(true)
		expect(WheelStats.of(animal(REF, { trained = trained({ stamina = 70 }) })).hp).toBe(1) -- (and nothing else with it)
	end)

	it("scales power and health by the War Camp, and starts the bar by its War Drums", function()
		local camped = WheelStats.of(animal(REF, { camp = { attack = 120, health = 150, charge = 100 } }))
		expect(math.abs(camped.power - 1.2) < 1e-9).toBeTruthy()
		expect(math.abs(camped.hp - 1.5) < 1e-9).toBeTruthy()
		expect(camped.charge).toBe(0) -- (100% of the drums is none)
		local drums = WheelStats.of(animal(REF, { camp = { attack = 100, health = 100, charge = 140 } }))
		expect(drums.charge).toBe(RumbleData.headStart(140) * 3)
		expect(drums.charge > 0).toBeTruthy()
		local most = WheelStats.of(animal(REF, { camp = { attack = 100, health = 100, charge = 100000 } }))
		expect(most.charge).toBe(W.K.power.MAX) -- (the bar's top and no more)
	end)

	it("makes a fighter the rules take from every species, untrained, at level 70 and at 140", function()
		local n = 0
		for _, sp in StationConfig.SPECIES do
			for _, level in { 0, 70, 140 } do
				local levels = {}
				for _, stat in STATS do
					levels[stat] = level
				end
				local a = {
					s = sp.id,
					stats = table.clone(sp.stats),
					trained = levels,
					camp = { attack = 130, health = 140, charge = 150 },
				}
				local sheet = WheelShow.setup({ a :: any }, nil, { { id = "shadow_knight" } })
				local run, why = W.new(sheet.fighters, 1, { fights = { sheet.fight } })
				expect(why).toBeNil()
				expect(run ~= nil).toBeTruthy()
				n += 1
			end
		end
		expect(n > 0 and n == 3 * #StationConfig.SPECIES).toBeTruthy() -- (every species, three levels each)
	end)
end)
