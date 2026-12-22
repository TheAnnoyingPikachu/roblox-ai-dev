--!strict
-- WheelPay (decision 0199, P10b): what the end of a Wheel Duel campaign fight pays and saves. It is the card campaign's
-- own bank and settle, so these specs hold it to exactly what they pay, and to nothing at all for a loss; the one
-- difference is the boss's chest, which holds reel cards in Profile.reels (P11c) and leaves the card combat's cards alone.
local T = require("./framework")
local ReelCards = require("../src/shared/ReelCards")
local Rng = require("../src/shared/Rng")
local RumbleCampaign = require("../src/shared/RumbleCampaign")
local RumbleData = require("../src/shared/RumbleData")
local StationProgress = require("../src/shared/StationProgress")
local WheelPay = require("../src/shared/WheelPay")
local WheelRun = require("../src/shared/WheelRun")

local describe, it, expect = T.describe, T.it, T.expect

type Profile = StationProgress.Profile

local DAY = 20797 -- a UTC day (days since 1970), as the server's StationRewards.day gives it
local LEVELS = WheelRun.LEVELS
local WON = { qtes = 10, landed = 10, fell = 0 } -- (three stars)
local FELL = { qtes = 10, landed = 10, fell = 1 } -- (two)

-- A save with three animals in the team, the starter cards, and `best` as its best battle.
local function player(best: number?): Profile
	local p = StationProgress.defaults(0)
	for _, s in { "jackal", "tortoise", "meerkat" } do
		StationProgress.give(p, s, nil, 1)
	end
	StationProgress.addCards(p, StationProgress.STARTER_CARDS)
	p.best = best or 0
	return p
end

-- The reel cards a save holds, as a line (the ids in order).
local function reelsOf(p: Profile): string
	local out = {}
	for _, id in ReelCards.ORDER do
		table.insert(out, `{id}={p.reels[id]}`)
	end
	return table.concat(out, ",")
end

local function reelsTotal(p: Profile): number
	local n = 0
	for _, c in p.reels do
		n += c
	end
	return n
end

-- Everything a fight's end could change in a save, as one line. `skipChest` leaves out the two things a boss's chest
-- writes (the card combat's cards and the Wheel's reel cards): the Wheel's chest is not the card combat's.
local function fingerprint(p: Profile, skipChest: boolean?): string
	local names = {}
	for k in p.cards do
		table.insert(names, k)
	end
	table.sort(names)
	local cards = {}
	for _, k in names do
		table.insert(cards, `{k}={p.cards[k]}`)
	end
	return table.concat(
		{
			p.coins,
			p.xp,
			p.samples,
			p.won,
			p.best,
			p.stars,
			p.chests,
			p.banked.day,
			table.concat(p.banked.list, ","),
			if skipChest then "" else table.concat(cards, ","),
			if skipChest then "" else reelsOf(p),
			if p.run then "run" else "norun",
		} :: { any },
		"|"
	)
end

local function run(stage: number, level: number, stars: { number }?): WheelRun.Run
	local r = WheelRun.new(stage, 3, 100) :: WheelRun.Run
	r.level = level
	r.stars = stars or table.create(level - 1, 3)
	return r
end

local function finish(r: WheelRun.Run, result: string, stats: any?): WheelRun.Outcome
	return WheelRun.finish(r, result, stats or WON, { 1, 1, 1 }, 200) :: WheelRun.Outcome
end

local DICE = Rng.seed(1, 2, 3)

describe("WheelPay a won level", function()
	it("banks the replay share the card campaign's bank pays, and moves nothing else", function()
		local p, want = player(10), player(10)
		local out = finish(run(2, 5), "won")
		expect(out.kind).toBe("next")
		local r, note, after = WheelPay.step(p, 2, 5, out, DAY, false, DICE)
		expect(r).toBe(p) -- (the server saves what comes back: it must be the profile that was changed)
		RumbleCampaign.bank(want, 2, 5, DAY)
		expect(fingerprint(p)).toBe(fingerprint(want))
		expect(note ~= nil and note.banked ~= nil and note.banked.coins > 0).toBeTruthy()
		expect((note :: any).settled).toBeNil()
		expect((note :: any).friend).toBe(false)
		expect(after).toBe(DICE) -- (the chest is not drawn until the boss falls)
		expect(p.best).toBe(10) -- (`best` moves only at the boss)
		expect(p.stars).toBe("")
	end)

	it("banks each level once a day: a second win of it that day pays nothing more, and still counts as won", function()
		local p = player(10)
		local out = finish(run(2, 5), "won")
		WheelPay.step(p, 2, 5, out, DAY, false, DICE)
		local coins, won = p.coins, p.won
		local _, note = WheelPay.step(p, 2, 5, out, DAY, false, DICE)
		expect(p.coins).toBe(coins)
		expect(p.won).toBe(won + 1)
		expect(note ~= nil and note.banked ~= nil and note.banked.already).toBe(true)
		WheelPay.step(p, 2, 5, out, DAY + 1, false, DICE) -- (a new day banks it again)
		expect(p.coins > coins).toBeTruthy()
	end)

	it("pays the friend bonus the card campaign's bank pays", function()
		local plain, friend, want = player(10), player(10), player(10)
		local out = finish(run(2, 5), "won")
		WheelPay.step(plain, 2, 5, out, DAY, false, DICE)
		local _, note = WheelPay.step(friend, 2, 5, out, DAY, true, DICE)
		RumbleCampaign.bank(want, 2, 5, DAY, true)
		expect(fingerprint(friend)).toBe(fingerprint(want))
		expect((note :: any).friend).toBe(true)
		expect(friend.coins > plain.coins).toBeTruthy()
	end)

	it("leaves a kept card run alone: the Wheel run is kept in memory, not in the save", function()
		local p = player(10)
		p.run = {
			stage = 2,
			level = 3,
			seed = 5,
			hp = { 1, 1, 1 },
			hand = {},
			points = 0,
			sets = 0,
			charge = 0,
			stars = { 2, 2 },
			at = 50,
		}
		WheelPay.step(p, 2, 5, finish(run(2, 5), "won"), DAY, false, DICE)
		expect(p.run ~= nil and p.run.level).toBe(3)
	end)

	it("pays nothing in a region that is closed to the save, and says so by a note with nothing banked", function()
		local p = player(0)
		local before = fingerprint(p)
		local r, note = WheelPay.step(p, 3, 1, finish(run(3, 1), "won"), DAY, false, DICE)
		expect(r).toBe(p)
		expect(fingerprint(p)).toBe(before)
		expect(note ~= nil and note.banked).toBeNil()
	end)
end)

describe("WheelPay a fight that is lost", function()
	it("pays and saves nothing: a lost level, a lost boss retry and the boss's first loss", function()
		local list = {
			finish(run(2, 4), "lost"),
			finish(run(2, LEVELS), "lost"), -- (the first loss to the boss is a retry)
			finish(
				(function()
					local r = run(2, LEVELS)
					r.retry = true
					return r
				end)(),
				"lost"
			),
		}
		expect(list[1].kind).toBe("lost")
		expect(list[2].kind).toBe("retry")
		expect(list[3].kind).toBe("lost")
		for _, out in list do
			local p = player(10)
			local before = fingerprint(p)
			local r, note, after = WheelPay.step(p, 2, 4, out, DAY, false, DICE)
			expect(r).toBe(p)
			expect(fingerprint(p)).toBe(before)
			expect(note).toBeNil()
			expect(after).toBe(DICE)
		end
	end)
end)

describe("WheelPay the boss falling", function()
	it(
		"banks the boss and settles the region with the ten levels' stars, as the card campaign does but for the chest",
		function()
			local stars = { 3, 3, 2, 3, 3, 3, 2, 3, 3 }
			local p, want = player(10), player(10)
			local out = finish(run(2, LEVELS, stars), "won", FELL)
			expect(out.kind).toBe("cleared")
			expect(#out.list).toBe(LEVELS)
			local r, note, after = WheelPay.step(p, 2, LEVELS, out, DAY, false, DICE)
			expect(r).toBe(p)
			RumbleCampaign.bank(want, 2, LEVELS, DAY)
			local _, _, _, settled = RumbleCampaign.settle(want, 2, out.list, DICE, false)
			expect(fingerprint(p, true)).toBe(fingerprint(want, true))
			local _, next = ReelCards.chest(2, RumbleCampaign.CHEST.first, DICE)
			expect(after).toBe(next) -- (the dice moved by the reel chest's draw and nothing else)
			expect(after ~= DICE).toBeTruthy() -- (the chest was drawn)
			expect(note ~= nil and note.settled ~= nil and settled ~= nil and note.settled.coins).toBe(settled.coins)
			expect((note :: any).settled.first).toBe(true)
			expect(p.best).toBe(RumbleData.number(2, LEVELS))
			expect(StationProgress.starsOf(p, RumbleData.number(2, LEVELS))).toBe(2)
			expect(StationProgress.starsOf(p, RumbleData.number(2, 3))).toBe(2)
			expect(p.run).toBeNil() -- (settle clears the kept card run, as after a card region)
		end
	)

	it("settles with the friend bonus the card campaign's settle pays", function()
		local out = finish(run(2, LEVELS, table.create(LEVELS - 1, 3)), "won")
		local plain, friend, want = player(10), player(10), player(10)
		WheelPay.step(plain, 2, LEVELS, out, DAY, false, DICE)
		local _, note = WheelPay.step(friend, 2, LEVELS, out, DAY, true, DICE)
		RumbleCampaign.bank(want, 2, LEVELS, DAY, true)
		local _, _, _, settled = RumbleCampaign.settle(want, 2, out.list, DICE, true)
		expect(fingerprint(friend, true)).toBe(fingerprint(want, true))
		expect(note ~= nil and note.settled ~= nil and settled ~= nil and note.settled.coins).toBe(settled.coins)
		expect(friend.coins > plain.coins).toBeTruthy()
	end)

	it("draws the same chest from the same dice, so a write that runs twice pays the same", function()
		local out = finish(run(1, LEVELS, table.create(LEVELS - 1, 3)), "won")
		local a, b = player(0), player(0)
		local _, na, sa = WheelPay.step(a, 1, LEVELS, out, DAY, false, DICE)
		local _, nb, sb = WheelPay.step(b, 1, LEVELS, out, DAY, false, DICE)
		expect(fingerprint(a)).toBe(fingerprint(b))
		expect(sa).toBe(sb)
		expect(table.concat((na :: any).settled.cards, ",")).toBe(table.concat((nb :: any).settled.cards, ","))
	end)

	it(
		"pays the chest in reel cards, 3 the first time and 1 on a replay, and never in the card combat's cards",
		function()
			local out = finish(run(2, LEVELS, table.create(LEVELS - 1, 3)), "won")
			local p = player(10)
			local before = table.clone(p.cards)
			local _, first = WheelPay.step(p, 2, LEVELS, out, DAY, false, DICE)
			local want, after = ReelCards.chest(2, RumbleCampaign.CHEST.first, DICE)
			expect(table.concat((first :: any).settled.cards, ",")).toBe(table.concat(want, ","))
			expect(reelsTotal(p)).toBe(RumbleCampaign.CHEST.first)
			for _, id in want do
				expect(p.reels[id] >= 1).toBe(true)
			end
			for _, kind in RumbleData.CARD_KINDS do
				expect(p.cards[kind]).toBe(before[kind])
			end
			local _, again = WheelPay.step(p, 2, LEVELS, out, DAY + 1, false, after)
			expect(#(again :: any).settled.cards).toBe(RumbleCampaign.CHEST.replay)
			expect(reelsTotal(p)).toBe(RumbleCampaign.CHEST.first + RumbleCampaign.CHEST.replay)
		end
	)

	it("holds only tier 1 in region 1's chest, and no chest at all for a won level that is not the boss", function()
		local p = player(0)
		local boss = finish(run(1, LEVELS, table.create(LEVELS - 1, 3)), "won")
		WheelPay.step(p, 1, 4, finish(run(1, 4), "won"), DAY, false, DICE)
		expect(reelsTotal(p)).toBe(0)
		WheelPay.step(p, 1, LEVELS, boss, DAY, false, DICE)
		expect(reelsTotal(p)).toBe(RumbleCampaign.CHEST.first)
		for id, count in p.reels do
			expect(count == 0 or ReelCards.TIER[id] == 1).toBe(true)
		end
	end)

	it("pays a replay of a cleared region less than its first clear", function()
		local out = finish(run(1, LEVELS, table.create(LEVELS - 1, 3)), "won")
		local p = player(0)
		local _, first = WheelPay.step(p, 1, LEVELS, out, DAY, false, DICE)
		local _, again = WheelPay.step(p, 1, LEVELS, out, DAY + 1, false, DICE)
		expect((first :: any).settled.first).toBe(true)
		expect((again :: any).settled.first).toBe(false)
		expect((again :: any).settled.coins < (first :: any).settled.coins).toBeTruthy()
	end)
end)

describe("WheelPay a whole region walked", function()
	it("pays a perfect walk of a region what its ten battles pay: every level banked, then the settling", function()
		local p = player(0)
		local r: WheelRun.Run? = WheelRun.new(1, 3, 100)
		local banked, state = 0, DICE
		local fought = 0
		while r do
			fought += 1
			local out = WheelRun.finish(r, "won", WON, { 1, 1, 1 }, 200) :: WheelRun.Outcome
			local _, note, after = WheelPay.step(p, 1, r.level, out, DAY, false, state)
			state = after
			banked += if note and note.banked then note.banked.coins else 0
			r = out.run
		end
		expect(fought).toBe(LEVELS)
		expect(p.best).toBe(RumbleData.number(1, LEVELS))
		expect(p.won).toBe(LEVELS)
		expect(#p.banked.list).toBe(LEVELS)
		expect(banked > 0).toBeTruthy()
		for n = 1, LEVELS do
			expect(StationProgress.starsOf(p, RumbleData.number(1, n))).toBe(3)
		end
	end)
end)
