--!strict
local T = require("./framework")
local StationConfig = require("../src/shared/StationConfig")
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

	it("names no shop that sells nothing and no group without a name (QA sweep, REL-10)", function()
		local selling = false
		for _, item in StationConfig.PRODUCTS do
			selling = selling or (item.beta == true and item.product ~= nil)
		end
		for _, n in StationNotices.LIST do
			for _, page in n.pages do
				expect(string.find(page.text, "the group", 1, true)).toBe(nil)
				if not selling then
					expect(string.find(page.text, "Beta Shop", 1, true)).toBe(nil)
				end
			end
		end
	end)

	it("welcomes without a word of the beta once BETA_GIFT is nil (QA sweep, REL-18)", function()
		local after = StationNotices.welcome(false)
		expect(after.id).toBe("welcome")
		expect(string.find(string.lower(after.sub), "beta", 1, true)).toBe(nil)
		for _, page in after.pages do
			expect(string.find(string.lower(`{page.title} {page.text}`), "beta", 1, true)).toBe(nil)
			expect(page.art == "guardian").toBe(false)
		end
		expect(#StationNotices.welcome(true).pages > #after.pages).toBe(true)
		local on = StationNotices.welcome(StationConfig.BETA_GIFT ~= nil)
		expect((StationNotices.find("welcome") :: StationNotices.Notice).sub).toBe(on.sub)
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
