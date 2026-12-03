--!strict
local T = require("./framework")
local StationNotices = require("../src/shared/StationNotices")
local StationProgress = require("../src/shared/StationProgress")

local describe, it, expect = T.describe, T.it, T.expect

describe("StationNotices", function()
	it("opens with the welcome, and every notice has an id a save can keep and pages to read", function()
		local seen = {}
		for _, n in StationNotices.LIST do
			expect(#n.id > 0 and #n.id <= 16).toBe(true)
			expect(seen[n.id]).toBe(nil)
			seen[n.id] = true
			expect(#n.pages >= 1).toBe(true)
			expect(StationNotices.find(n.id)).toBe(n)
		end
		expect(seen.welcome).toBe(true)
		expect(StationNotices.find("nope")).toBe(nil)
	end)

	it("is unread until the save says it was read, once, and the save keeps that", function()
		local p = StationProgress.defaults(0)
		expect(#StationNotices.unread(p.notices)).toBe(#StationNotices.LIST)
		StationProgress.readNotice(p, "welcome")
		StationProgress.readNotice(p, "welcome")
		expect(#p.notices).toBe(1)
		expect(#StationNotices.unread(p.notices)).toBe(#StationNotices.LIST - 1)
		expect(#StationProgress.sanitize(p, 0).notices).toBe(1)
		local junk = StationProgress.sanitize({ notices = { "welcome", "welcome", 7, string.rep("x", 40) } }, 0)
		expect(#junk.notices).toBe(1)
	end)
end)
