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

	it("is the save's own list of card ids, so a card the pool gains or loses is a save change (VERSION)", function()
		expect(#StationProgress.REEL_IDS).toBe(#W.CARD_POOL)
		for _, id in StationProgress.REEL_IDS do
			expect(table.find(W.CARD_POOL, id) ~= nil).toBe(true)
			expect(table.find(ReelCards.ORDER, id) ~= nil).toBe(true)
		end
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
		for _, reels in W.REELS do
			expect(#reels.bot + ReelCards.BUDGET < K.reel.EFFECT_MAX).toBe(true)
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
	local function last(f: W.Fighter): string
		local bot = f.bot :: { string }
		return bot[#bot]
	end

	it("hands a person with no cards the very fighters they gave: the same sheet", function()
		local t = team()
		local fitted = ReelCards.fit(t, ReelCards.fromCards({}))
		expect(#fitted).toBe(#t)
		for i, f in fitted do
			expect(f == t[i]).toBe(true)
			expect(f.bot).toBeNil()
		end
	end)

	it("gives the first animal the best card in stock, one copy each, and the next animal the next", function()
		local fitted = ReelCards.fit(team(), { amp3 = 1, dbl = 1, pass = 5 })
		expect(#(fitted[1].bot :: { string })).toBe(10) -- (a nine-slot reel and the one card)
		expect(last(fitted[1])).toBe("amp3")
		expect(last(fitted[2])).toBe("dbl")
		expect(last(fitted[3])).toBe("pass")
		expect(last(fitted[4])).toBe("pass")
	end)

	it("puts the card on the end of the animal's own kit's reel: a wolf keeps the wolf's, not the tiger's", function()
		local fitted = ReelCards.fit({
			{ id = "a", class = "attack", hp = 10, kit = "tiger" },
			{ id = "b", class = "attack", hp = 10, kit = "wolf" },
			{ id = "c", class = "utility", hp = 10 },
			{ id = "d", class = "defense", hp = 10 },
		}, { amp3 = 1, dbl = 1, half = 1, clutch = 1 })
		for i, kit in { "tiger", "wolf", "owl", "rhino" } do
			local bot = fitted[i].bot :: { string }
			expect(#bot).toBe(10)
			for j = 1, 9 do
				expect(bot[j]).toBe(W.REELS[kit].bot[j])
			end
		end
		expect(W.REELS.tiger.bot[4] ~= W.REELS.wolf.bot[4]).toBe(true) -- (the two kits do differ, so this tells them apart)
	end)

	it("runs out: a card of which there is one is on one animal, and the rest are passed on unchanged", function()
		local t = team()
		local fitted = ReelCards.fit(t, { dbl = 1 })
		expect(fitted[1].bot ~= nil).toBe(true)
		expect(fitted[2] == t[2] and fitted[3] == t[3] and fitted[4] == t[4]).toBe(true)
	end)

	it("never changes the owned counts, the team given or the kit's own reel", function()
		local t = team()
		local owned = { amp3 = 2, dbl = 1 }
		local before = #W.REELS.tiger.bot
		ReelCards.fit(t, owned)
		expect(owned.amp3).toBe(2)
		expect(owned.dbl).toBe(1)
		expect(t[1].bot).toBeNil()
		expect(#W.REELS.tiger.bot).toBe(before)
	end)

	it("leaves an animal that came with its own reel alone, and a card it would have taken goes to the next", function()
		local t = team()
		t[1].bot = { "skull", "dbl" }
		local fitted = ReelCards.fit(t, { amp3 = 1 })
		expect(fitted[1] == t[1]).toBe(true)
		expect(#(t[1].bot :: { string })).toBe(2)
		expect(last(fitted[2])).toBe("amp3") -- (the one copy was not spent on the animal that could not wear it)
		expect(fitted[2] ~= t[2]).toBe(true)
	end)

	it("takes a count that is junk as none, and an animal of a class it does not know as it came", function()
		local fitted = ReelCards.fit(
			{ { id = "a", class = "mage", hp = 10 }, { id = "b", class = "attack", hp = 10 } },
			{
				amp3 = 0 / 0,
				dbl = -1,
				half = "5",
				clutch = math.huge,
				under = true,
				pass = 1,
			} :: any
		)
		expect(fitted[1].bot).toBeNil()
		expect(last(fitted[2])).toBe("pass") -- (the one real count, last in the order, and the mage did not eat it)
	end)

	it(
		"makes a team the rules play, the stage's own fighters too, and the same run over two fits is the same run",
		function()
			local owned = ReelCards.fromCards({ a3 = 2, u3 = 1, sweep = 1 })
			local a = W.new(ReelCards.fit(team(), owned), 5)
			local b = W.new(ReelCards.fit(team(), owned), 5)
			assert(a and b, "both must make a run")
			expect(#a.me[1].bot).toBe(#W.REELS[a.me[1].kit].bot + 1)
			expect(a.rng).toBe(b.rng)
			-- WheelShow's fighters carry every stat the rules take: a fit of them must still make a run
			local sheet = WheelShow.fighters({ { s = "jackal" }, { s = "tortoise" }, { s = "meerkat" } } :: any, nil)
			local run = W.new(ReelCards.fit(sheet, { amp3 = 1, dbl = 1, pass = 1 }), 1)
			assert(run, "the stage's fighters, fitted, must make a run")
			expect(#run.me).toBe(3)
			for _, u in run.me do
				expect(#u.bot).toBe(10)
				expect(u.strength > 0 and u.maxHp > 0).toBe(true) -- (nothing else of the fighter was lost)
			end
		end
	)
end)
