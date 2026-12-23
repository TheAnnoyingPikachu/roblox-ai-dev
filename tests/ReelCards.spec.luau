--!strict
-- ReelCards (decision 0199, P11a): the permanent reel cards' model. Draft numbers, so the specs hold the shape (what is
-- kept, what converts, what is fitted) and not the values the owner may still change.
local T = require("./framework")
local ReelCards = require("../src/shared/ReelCards")
local Rng = require("../src/shared/Rng")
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

describe("ReelCards.chest (P11c)", function()
	local function held(stage: number): number
		local n = 0
		for _, w in ReelCards.holds(stage) do
			if w > 0 then
				n += 1
			end
		end
		return n
	end

	it("gives every card of the pool a tier, and a region holds the tiers it has reached", function()
		for _, id in ReelCards.ORDER do
			local tier = ReelCards.TIER[id]
			expect(tier == 1 or tier == 2 or tier == 3).toBe(true)
			expect(ReelCards.WEIGHT[tier] >= 1).toBe(true)
		end
		expect(held(0)).toBe(0)
		expect(held(1) > 0).toBe(true)
		local last = held(1)
		for stage = 2, 10 do
			expect(held(stage) >= last).toBe(true) -- (a later region holds no fewer cards)
			last = held(stage)
		end
		expect(held(10)).toBe(#ReelCards.ORDER) -- (clutch and under have no old card to convert from: the chest is their only way in)
		expect(ReelCards.holds(10).clutch > 0 and ReelCards.holds(10).under > 0).toBe(true)
		-- region 1's chest holds the lowest tier alone
		for id, w in ReelCards.holds(1) do
			expect(w > 0).toBe(ReelCards.TIER[id] == 1)
		end
	end)

	it("rolls the cards asked for, only ones the region holds, and the same from the same dice", function()
		local seed = Rng.seed(7, 8, 9)
		for stage = 1, 10 do
			local holds = ReelCards.holds(stage)
			local a, sa = ReelCards.chest(stage, 3, seed)
			local b, sb = ReelCards.chest(stage, 3, seed)
			expect(#a).toBe(3)
			expect(table.concat(a, ",")).toBe(table.concat(b, ","))
			expect(sa).toBe(sb)
			expect(sa ~= seed).toBe(true)
			for _, id in a do
				expect(holds[id] ~= nil and holds[id] > 0).toBe(true)
			end
		end
	end)

	it("threads the dice through the draws: a chest is not one card n times, and splits where it was rolled", function()
		local seed = Rng.seed(11, 12, 13)
		local many = ReelCards.chest(10, 300, seed)
		local distinct: { [string]: boolean } = {}
		for _, id in many do
			distinct[id] = true
		end
		local kinds = 0
		for _ in distinct do
			kinds += 1
		end
		expect(kinds > 5).toBe(true)
		local whole, after = ReelCards.chest(7, 3, seed)
		local one, mid = ReelCards.chest(7, 1, seed)
		local two, last = ReelCards.chest(7, 2, mid)
		expect(table.concat(whole, ",")).toBe(one[1] .. "," .. table.concat(two, ","))
		expect(after).toBe(last)
	end)

	it("draws nothing, and leaves the dice, for no cards or for a region that holds none", function()
		local seed = Rng.seed(1)
		local none, s1 = ReelCards.chest(3, 0, seed)
		expect(#none).toBe(0)
		expect(s1).toBe(seed)
		for _, stage in { 0, -2, 0 / 0, "5" :: any, nil :: any } do
			local got, s2 = ReelCards.chest(stage, 3, seed)
			expect(#got).toBe(0)
			expect(s2).toBe(seed)
		end
	end)

	it("weights a card by its tier, and brings every card of the pool by region 10", function()
		local counts: { [string]: number } = {}
		local state = Rng.seed(3, 1, 4)
		for _ = 1, 3000 do
			local got
			got, state = ReelCards.chest(10, 1, state)
			counts[got[1]] = (counts[got[1]] or 0) + 1
		end
		for _, id in ReelCards.ORDER do
			expect((counts[id] or 0) > 0).toBe(true)
		end
		expect(counts.steady > counts.under).toBe(true) -- (tier 1 by 6, tier 2 by 3, tier 3 by 1)
		expect(counts.under > counts.amp3).toBe(true)
		state = Rng.seed(2, 7, 1)
		for _ = 1, 500 do
			local got
			got, state = ReelCards.chest(1, 1, state)
			expect(ReelCards.TIER[got[1]]).toBe(1)
		end
	end)

	it("names a card as the cards show it, and an unknown id as itself", function()
		expect(ReelCards.name("amp3")).toBe("3x")
		expect(ReelCards.name("steady")).toBe("Steady Hand")
		expect(ReelCards.name("net")).toBe("Safety Net")
		expect(ReelCards.name("ppay")).toBe("Perfect Pay")
		expect(ReelCards.name("nothing")).toBe("nothing")
	end)
end)

describe("ReelCards.owned (the view a person wears from, P15b)", function()
	it("is what a person with no cards of either kind wears: every id there, none of them held", function()
		local owned = ReelCards.owned({}, {})
		for _, id in ReelCards.ORDER do
			expect(owned[id]).toBe(0)
		end
	end)

	it("adds the reel cards held to what the old cards are worth, per card", function()
		local owned = ReelCards.owned({ hunter = 2, amp3 = 1 }, { a1 = 3, a3 = 4, d1 = 1 })
		expect(owned.hunter).toBe(5) -- 2 held + a1 x3
		expect(owned.amp3).toBe(5) -- 1 held + a3 x4
		expect(owned.steady).toBe(1) -- d1 only
		expect(owned.dbl).toBe(0)
	end)

	it("takes the starter cards of a new save as the three cards they are worth", function()
		local owned = ReelCards.owned({}, StationProgress.STARTER_CARDS)
		expect(owned.hunter).toBe(3)
		expect(owned.steady).toBe(3)
		expect(owned.cheer).toBe(3)
		local total = 0
		for _, n in owned do
			total += n
		end
		expect(total).toBe(9)
	end)

	it("keeps a card at the most when the two kinds add up past it, and takes no junk for a count", function()
		local owned = ReelCards.owned(
			{ hunter = 90, opener = 0 / 0, amp3 = "3", dbl = -4, half = math.huge } :: any,
			{ a1 = 40, a2 = 2.9, nope = 7 } :: any
		)
		expect(owned.hunter).toBe(ReelCards.MAX)
		expect(owned.opener).toBe(2)
		expect(owned.amp3).toBe(0)
		expect(owned.dbl).toBe(0)
		expect(owned.half).toBe(0)
		expect(owned.nope).toBeNil()
	end)

	it("changes neither table it is given", function()
		local reels, cards = { hunter = 2 }, { a1 = 3 }
		ReelCards.owned(reels, cards)
		expect(reels.hunter).toBe(2)
		expect(cards.a1).toBe(3)
		local kept = 0
		for _ in reels do
			kept += 1
		end
		for _ in cards do
			kept += 1
		end
		expect(kept).toBe(2) -- (no key was added to either)
	end)

	it("fits a team the same as the cards held and the cards converted separately would", function()
		local t = team()
		local both = ReelCards.fit(t, ReelCards.owned({ amp3 = 1 }, { d1 = 1, u1 = 1 }))
		local plain = ReelCards.fit(t, { amp3 = 1, steady = 1, cheer = 1 })
		for i = 1, #t do
			expect(table.concat(both[i].bot or {}, ",")).toBe(table.concat(plain[i].bot or {}, ","))
		end
		local first = both[1].bot :: { string }
		expect(first[#first]).toBe("amp3")
	end)

	it("has a new save's team wear its best starter card first: hunters, one an animal, then a steady", function()
		local fitted = ReelCards.fit(team(), ReelCards.owned({}, StationProgress.STARTER_CARDS))
		local worn = {}
		for _, f in fitted do
			local bot = f.bot :: { string }
			table.insert(worn, bot[#bot])
		end
		expect(table.concat(worn, ",")).toBe("hunter,hunter,hunter,steady")
	end)
end)
