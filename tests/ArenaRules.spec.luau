--!strict
local T = require("./framework")
local ArenaRules = require("../src/shared/ArenaRules")
local LobbyRules = require("../src/shared/LobbyRules")

local describe, it, expect = T.describe, T.it, T.expect

describe("ArenaRules", function()
	it("has an arena for each of a server's players", function()
		expect(ArenaRules.COUNT).toBe(LobbyRules.PLAYERS)
		expect(ArenaRules.COUNT).toBe(9)
	end)

	it("has one free for the last player when every other player holds one", function()
		local untils = table.create(ArenaRules.COUNT, 0)
		for a = 1, LobbyRules.PLAYERS - 1 do -- (a Rumble battle holds its arena without end)
			untils[a] = math.huge
		end
		expect(ArenaRules.pick(untils, 100)).toBe(LobbyRules.PLAYERS)
	end)

	it("ends a battle five minutes after its last move, not before", function()
		expect(ArenaRules.IDLE).toBe(300)
		expect(ArenaRules.idle(1000, 1000)).toBe(false)
		expect(ArenaRules.idle(1000, 1299.9)).toBe(false)
		expect(ArenaRules.idle(1000, 1300)).toBe(true)
		expect(ArenaRules.idle(1000, 5000)).toBe(true)
	end)

	it("gives an empty arena before one still showing a finished fight, the lowest on a tie", function()
		expect(ArenaRules.pick({ 0, 0, 0, 0 }, 100)).toBe(1)
		expect(ArenaRules.pick({ 90, 0, 0, 0 }, 100)).toBe(2)
		expect(ArenaRules.pick({ 120, 95, 0, 0 }, 100)).toBe(3)
		expect(ArenaRules.pick({ 120, 95, 130, 99 }, 100)).toBe(2)
	end)

	it("gives none when all four are busy, and when the first frees", function()
		local a, at = ArenaRules.pick({ 140, 125, 160, 130 }, 100)
		expect(a).toBeNil()
		expect(at).toBe(125)
		expect(ArenaRules.wait(at, 100)).toBe(25)
		expect(ArenaRules.wait(100.2, 100)).toBe(1)
	end)

	it("keeps a run in its own arena, or none while it is taken", function()
		expect(ArenaRules.pick({ 0, 0, 0, 0 }, 100, 3)).toBe(3)
		local a, at = ArenaRules.pick({ 0, 0, 150, 0 }, 100, 3)
		expect(a).toBeNil()
		expect(at).toBe(150)
	end)
end)
