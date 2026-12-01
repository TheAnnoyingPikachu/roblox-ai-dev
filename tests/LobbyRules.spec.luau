--!strict
local T = require("./framework")
local LobbyRules = require("../src/shared/LobbyRules")

local describe, it, expect = T.describe, T.it, T.expect

local function taken(slots: { number }): { [number]: boolean }
	local out = {}
	for _, s in slots do
		out[s] = true
	end
	return out
end

describe("LobbyRules", function()
	it("holds 12 players in four groups of three", function()
		expect(LobbyRules.PLAYERS).toBe(12)
		expect(LobbyRules.group(1)).toBe(1)
		expect(LobbyRules.group(3)).toBe(1)
		expect(LobbyRules.group(4)).toBe(2)
		expect(LobbyRules.group(12)).toBe(4)
		expect(table.concat(LobbyRules.slots(2), ",")).toBe("4,5,6")
	end)

	it("spreads players without friends over the groups, one each first", function()
		local t = {}
		local got = {}
		for _ = 1, 12 do
			local slot = LobbyRules.place(t) :: number
			t[slot] = true
			table.insert(got, slot)
		end
		expect(table.concat(got, ",")).toBe("1,4,7,10,2,5,8,11,3,6,9,12")
		expect(LobbyRules.place(t)).toBeNil()
	end)

	it("puts a player in the group their friend is in", function()
		expect(LobbyRules.place(taken({ 1, 4, 7 }), { 7 })).toBe(8)
		expect(LobbyRules.place(taken({ 1, 4, 7, 8 }), { 7, 8 })).toBe(9)
	end)

	it("picks the group with the most friends that still has room", function()
		-- two friends in group 1 (full), one in group 3
		expect(LobbyRules.place(taken({ 1, 2, 3, 7 }), { 1, 2, 7 })).toBe(8)
		-- one friend in group 1, two in group 2
		expect(LobbyRules.place(taken({ 1, 4, 5 }), { 1, 4, 5 })).toBe(6)
	end)

	it("falls back to the emptiest group when every friend's group is full", function()
		expect(LobbyRules.place(taken({ 1, 2, 3, 4 }), { 1 })).toBe(7)
	end)

	it("ignores friend slots that are empty or not slots", function()
		expect(LobbyRules.place(taken({ 1 }), { 5, 0, 13, 2.5 })).toBe(4)
	end)

	it("reuses a slot someone left", function()
		local t = taken({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12 })
		expect(LobbyRules.place(t)).toBe(11)
	end)
end)
