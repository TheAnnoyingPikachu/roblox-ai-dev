--!strict
-- ReelCards (decision 0199, P11a): the permanent reel cards' model. Draft numbers, so the specs hold the shape (what is
-- kept, what converts, what is fitted) and not the values the owner may still change.
local T = require("./framework")
local ReelCards = require("../src/shared/ReelCards")
local RumbleData = require("../src/shared/RumbleData")
local StationProgress = require("../src/shared/StationProgress")
local W = require("../src/shared/WheelDuelRules")
local WheelShow = require("../src/shared/WheelShow")

local describe, it, expect = T.describe, T.it, T.expect
local K = W.K

local function team(): { W.Fighter }
	local out = {}
	for _, f in W.DEFAULT_TEAM do
		table.insert(out, table.clone(f))
	end
	return out
end

describe("ReelCards data", function()
	it("orders every card of the rules' pool once, so none is left out of a fit", function()
		local seen: { [string]: boolean } = {}
		for _, id in ReelCards.ORDER do
			expect(seen[id]).toBeNil()
			seen[id] = true
			expect(table.find(W.CARD_POOL, id) ~= nil).toBe(true)
		end
		expect(#ReelCards.ORDER).toBe(#W.CARD_POOL)
	end)

	it("converts every old card kind, each to a different card of the pool", function()
		local targets: { [string]: string } = {}
		for _, kind in RumbleData.CARD_KINDS do
			local id = ReelCards.CONVERT[kind]
			expect(id ~= nil).toBe(true)
			expect(table.find(W.CARD_POOL, id) ~= nil).toBe(true)
			expect(targets[id]).toBeNil() -- (one to one: no two old cards land on one)
			targets[id] = kind
		end
		for kind in ReelCards.CONVERT do
			expect(table.find(RumbleData.CARD_KINDS, kind) ~= nil).toBe(true) -- (and no row for a kind that is not one)
		end
	end)

	it("leaves a stage pick room above the base reel and a budget", function()
		for kit, reels in W.REELS do
			expect(#reels.bot + ReelCards.BUDGET < K.reel.EFFECT_MAX).toBe(true)
			expect(kit ~= nil).toBe(true)
		end
		expect(ReelCards.MAX).toBe(StationProgress.MAX_CARDS)
	end)
end)

describe("ReelCards.fromCards", function()
	it("turns the starter cards into three each of their three reel cards, and every other id into 0", function()
		local owned = ReelCards.fromCards(StationProgress.STARTER_CARDS)
		for _, id in ReelCards.ORDER do
			expect(owned[id] ~= nil).toBe(true) -- (dense)
		end
		expect(owned.hunter).toBe(3)
		expect(owned.steady).toBe(3)
		expect(owned.cheer).toBe(3)
		local total = 0
		for _, n in owned do
			total += n
		end
		expect(total).toBe(9)
	end)

	it("keeps each count at the most, drops kinds it does not know, and takes no junk for a count", function()
		local owned =
			ReelCards.fromCards({ a1 = 500, a2 = 2.9, a3 = -4, d1 = 0 / 0, d2 = math.huge, d3 = "3", nope = 7 } :: any)
		expect(owned.hunter).toBe(ReelCards.MAX)
		expect(owned.opener).toBe(2)
		expect(owned.amp3).toBe(0)
		expect(owned.steady).toBe(0)
		expect(owned.slow).toBe(0)
		expect(owned.net).toBe(0)
		expect(owned.nope).toBeNil()
		expect(next(ReelCards.fromCards({}) :: any) ~= nil).toBe(true)
	end)
end)

describe("ReelCards.fit", function()
	it("hands a person with no cards the very fighters they gave: the same sheet", function()
		local t = team()
		local fitted = ReelCards.fit(t, ReelCards.fromCards({}))
		expect(#fitted).toBe(#t)
		for i, f in fitted do
			expect(f == t[i]).toBe(true)
		end
		for i = 1, 3 do
			local a = W.new(ReelCards.fit(team(), {}), i)
			local b = W.new(team(), i)
			assert(a and b, "both must make a run")
			expect(a.rng).toBe(b.rng)
			expect(#a.me).toBe(#b.me)
		end
	end)

	it("gives the first animal the best card in stock, one copy each, and the next animal the next", function()
		local fitted = ReelCards.fit(team(), { amp3 = 1, dbl = 1, pass = 5 })
		local base = #W.REELS[fitted[1].kit or W.KIT_OF[fitted[1].class]].bot
		expect(fitted[1].bot ~= nil and #(fitted[1].bot :: { string }) == base + 1).toBe(true)
		expect((fitted[1].bot :: { string })[base + 1]).toBe("amp3")
		expect((fitted[2].bot :: { string })[#(fitted[2].bot :: { string })]).toBe("dbl")
		expect((fitted[3].bot :: { string })[#(fitted[3].bot :: { string })]).toBe("pass")
		expect((fitted[4].bot :: { string })[#(fitted[4].bot :: { string })]).toBe("pass")
	end)

	it("runs out: a card of which there is one is on one animal, and the rest are passed on unchanged", function()
		local t = team()
		local fitted = ReelCards.fit(t, { dbl = 1 })
		expect(fitted[1].bot ~= nil).toBe(true)
		expect(fitted[2] == t[2] and fitted[3] == t[3] and fitted[4] == t[4]).toBe(true)
	end)

	it("changes neither the team given nor an animal that came with its own reel", function()
		local t = team()
		t[1].bot = { "skull", "dbl" }
		local before = #W.REELS.tiger.bot
		local fitted = ReelCards.fit(t, { amp3 = 9 })
		expect(fitted[1] == t[1]).toBe(true)
		expect(#(t[1].bot :: { string })).toBe(2)
		expect(t[2].bot).toBeNil()
		expect(#W.REELS.tiger.bot).toBe(before) -- (nor the kit's own reel)
		expect(fitted[2] ~= t[2]).toBe(true)
	end)

	it("takes a count that is junk as none, and an animal of a class it does not know as it came", function()
		local fitted = ReelCards.fit(
			{ { id = "a", class = "mage", hp = 10 }, { id = "b", class = "attack", hp = 10 } },
			{
				amp3 = 0 / 0,
				dbl = -1,
				half = 2,
			} :: any
		)
		expect(fitted[1].bot).toBeNil()
		expect((fitted[2].bot :: { string })[#(fitted[2].bot :: { string })]).toBe("half")
	end)

	it("makes a team the rules play, and the same run over two fits is the same run", function()
		local owned = ReelCards.fromCards({ a3 = 2, u3 = 1, sweep = 1 })
		local a = W.new(ReelCards.fit(team(), owned), 5)
		local b = W.new(ReelCards.fit(team(), owned), 5)
		assert(a and b, "both must make a run")
		expect(#a.me[1].bot).toBe(#W.REELS[a.me[1].kit].bot + 1)
		expect(a.rng).toBe(b.rng)
		-- and it plays on the stage's own fighters (WheelShow's), not only the rules' sample team
		local sheet = WheelShow.fighters({ { s = "lion" } :: any }, nil)
		expect(#ReelCards.fit(sheet, { amp3 = 1 })).toBe(#sheet)
	end)
end)
