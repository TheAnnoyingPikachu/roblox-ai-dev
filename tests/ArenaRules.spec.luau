--!strict
local T = require("./framework")
local ArenaRules = require("../src/shared/ArenaRules")

local describe, it, expect = T.describe, T.it, T.expect

describe("ArenaRules", function()
	it("has four arenas", function()
		expect(ArenaRules.COUNT).toBe(4)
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
