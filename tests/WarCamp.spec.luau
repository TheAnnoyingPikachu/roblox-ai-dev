--!strict
-- The War Camp (decision 0145): the Armory, War Banners and War Drums raise the attack, health and power charge of
-- the player's own animals in a wave fight.
local T = require("./framework")
local BattleRules = require("../src/shared/BattleRules")
local StationConfig = require("../src/shared/StationConfig")
local StationProgress = require("../src/shared/StationProgress")

local describe, it, expect = T.describe, T.it, T.expect

-- A save with a lion on the team and an elephant as its Titan, and the War Camp at `level` (0 to 5).
local function camp(level: number): StationProgress.Profile
	local p = StationProgress.defaults(0)
	p.coins, p.samples = 1e9, 1e6
	p = StationProgress.give(p, "lion", nil, 10)
	p = StationProgress.give(p, "elephant", nil, 10)
	for _ = 1, level do
		for _, id in { "armory", "banners", "drums" } do
			local ok
			p, ok = StationProgress.upgrade(p, id, 0)
			expect(ok).toBe(true)
		end
	end
	return p
end

describe("WarCamp", function()
	it("gives each level's value, at the Brooder's prices", function()
		local brooder = StationConfig.upgrade("brooder") :: StationConfig.Upgrade
		local values = {
			armory = { 105, 110, 116, 123, 130 },
			banners = { 105, 110, 116, 123, 130 },
			drums = { 110, 120, 130, 140, 150 },
		}
		for id, want in values do
			local u = StationConfig.upgrade(id) :: StationConfig.Upgrade
			expect(u.base).toBe(100)
			expect(#u.levels).toBe(5)
			for level = 0, 5 do
				expect(StationProgress.value(camp(level), id)).toBe(if level == 0 then 100 else want[level])
			end
			for level, cost in u.levels do
				expect(cost.coins).toBe(brooder.levels[level].coins)
				expect(cost.samples).toBe(brooder.levels[level].samples)
			end
		end
	end)

	it("changes nothing at level 0", function()
		local p = camp(0)
		local team = StationProgress.fighters(p)
		local _, stored = StationProgress.find(p, p.team[1])
		expect(team[1]).toBe(stored) -- not even a copy
		expect((team[2] :: any).camp).toBeNil()
	end)

	it("raises its owner's animals' attack, health and charge, and leaves the save untouched", function()
		local plain, top = StationProgress.fighters(camp(0)), StationProgress.fighters(camp(5))
		for k = 1, 2 do
			local a, b = BattleRules.fighter(plain[k] :: any, 1, k), BattleRules.fighter(top[k] :: any, 1, k)
			expect(b.dmg).toBe(a.dmg * 130 // 100)
			expect(b.maxHp).toBe(a.maxHp * 130 // 100)
			expect(b.gain).toBe(a.gain * 150 / 100) -- the meter fills half as fast again
			expect(b.gain > a.gain).toBe(true)
		end
		local p = camp(5)
		local _, stored = StationProgress.find(p, p.team[1])
		expect((stored :: any).camp).toBeNil()
	end)

	it("in a shared fight, applies each member's War Camp to their own animals only", function()
		local team, plainTeam = {}, {}
		for k, p in { camp(5), camp(0) } do -- member 1 has the whole War Camp, member 2 none
			for _, a in StationProgress.fighters(p) do
				local mine = table.clone(a) :: any
				mine.owner = k
				table.insert(team, mine)
			end
			for _, a in StationProgress.fighters(camp(0)) do
				local mine = table.clone(a) :: any
				mine.owner = k
				table.insert(plainTeam, mine)
			end
		end
		local got, plain = BattleRules.lineup(team, 1), BattleRules.lineup(plainTeam, 1)
		for i, f in got do
			if f.owner == 1 then
				expect(f.dmg > plain[i].dmg).toBe(true)
				expect(f.maxHp > plain[i].maxHp).toBe(true)
				expect(f.gain > plain[i].gain).toBe(true)
			else
				expect(f.dmg).toBe(plain[i].dmg)
				expect(f.maxHp).toBe(plain[i].maxHp)
				expect(f.gain).toBe(plain[i].gain)
			end
		end
	end)
end)
