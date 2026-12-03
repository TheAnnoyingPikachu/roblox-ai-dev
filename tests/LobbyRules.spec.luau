--!strict
local T = require("./framework")
local LobbyRules = require("../src/shared/LobbyRules")

local describe, it, expect = T.describe, T.it, T.expect

describe("LobbyRules", function()
	it("gives each of 9 players a ranch of their own, lowest first, then none", function()
		expect(LobbyRules.PLAYERS).toBe(9)
		local t = {}
		for k = 1, LobbyRules.PLAYERS do
			local slot = LobbyRules.place(t) :: number
			expect(slot).toBe(k)
			t[slot] = true
		end
		expect(LobbyRules.place(t)).toBeNil()
	end)

	it("reuses a slot someone left", function()
		local t = {}
		for k = 1, LobbyRules.PLAYERS do
			t[k] = k ~= 7
		end
		expect(LobbyRules.place(t)).toBe(7)
	end)
end)
