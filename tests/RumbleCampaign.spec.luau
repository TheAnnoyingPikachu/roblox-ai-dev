--!strict
local T = require("./framework")
local LevelRules = require("../src/shared/LevelRules")
local Rng = require("../src/shared/Rng")
local RumbleCampaign = require("../src/shared/RumbleCampaign")
local RumbleData = require("../src/shared/RumbleData")
local RumbleRules = require("../src/shared/RumbleRules")
local StationConfig = require("../src/shared/StationConfig")
local StationIntro = require("../src/shared/StationIntro")
local StationProgress = require("../src/shared/StationProgress")

local describe, it, expect = T.describe, T.it, T.expect

type Profile = StationProgress.Profile

-- A save with a Jackal, a Tortoise and a Meerkat in the team, the starter cards, and `best` as its best battle.
local function player(best: number?): Profile
	local p = StationProgress.defaults(0)
	for _, s in { "jackal", "tortoise", "meerkat" } do
		StationProgress.give(p, s, nil, 1)
	end
	StationProgress.addCards(p, StationProgress.STARTER_CARDS)
	p.best = best or 0
	return p
end

-- What wave `n` pays in full and on a replay.
local function pays(n: number): ({ number }, { number })
	return { LevelRules.reward(n, 0), LevelRules.xp(n, 0), LevelRules.samples(n, 0) }, {
		LevelRules.reward(n, n),
		LevelRules.xp(n, n),
		LevelRules.samples(n, n),
	}
end

local TWOS = table.create(RumbleRules.LEVELS, 2)
local DAY = 20797 -- a UTC day (days since 1970), as the server's StationRewards.day gives it

describe("RumbleCampaign: who may play what (decision 0167)", function()
	it("opens a region once the one before it is cleared, to a save with a team", function()
		local p = player()
		expect(RumbleCampaign.canStart(p, 1)).toBe(true)
		expect(select(2, RumbleCampaign.canStart(p, 2))).toBe("closed")
		p.best = 9
		expect(select(2, RumbleCampaign.canStart(p, 2))).toBe("closed")
		p.best = 10
		expect(RumbleCampaign.canStart(p, 2)).toBe(true)
		expect(select(2, RumbleCampaign.canStart(p, 3))).toBe("closed")
		p.best = 300 -- (a save far along the real-time waves)
		expect(RumbleCampaign.canStart(p, 10)).toBe(true)
		for _, stage in { 0, 11, 1.5, -1 } do
			expect(select(2, RumbleCampaign.canStart(p, stage))).toBe("stage")
		end
		expect(select(2, RumbleCampaign.canStart(p, "2" :: any))).toBe("stage")
		expect(select(2, RumbleCampaign.canStart(StationProgress.defaults(0), 1))).toBe("no_team")
	end)

	-- QA sweep, PLAY-22 and PLAY-24: a campaign player was told of waves, and "Your best wave is 0" after nine wins
	it("names the boss that opens what a best wave opens", function()
		for wave, region in { [5] = 1, [10] = 1, [20] = 2, [80] = 8, [100] = 10 } do
			expect(RumbleCampaign.gate(wave)).toBe(region)
		end
	end)

	it("says which region and level the next battle is, a kept run's level first", function()
		local function at(p: Profile, now: number): string
			local region, level = RumbleCampaign.here(p, 3, now)
			return `{region}.{level}`
		end
		expect(at(player(), 0)).toBe("1.1")
		expect(at(player(9), 0)).toBe("1.1")
		expect(at(player(10), 0)).toBe("2.1")
		expect(at(player(100), 0)).toBe("10.1") -- all won: the last region again
		local p = player(10)
		p.run = { stage = 2, level = 7, hp = { 1, 1, 1 }, at = 50 } :: any
		expect(at(p, 60)).toBe("2.7")
		expect(at(p, 50 + StationProgress.RUN_SECONDS + 1)).toBe("2.1") -- the run is no longer kept
	end)

	it("unlocks Sell, combos and items when region 1's boss has fallen", function()
		for best, open in { [0] = false, [9] = false, [10] = true, [55] = true } do
			local u = RumbleCampaign.unlocks(best)
			expect(`{best} {u.sell} {u.combos} {u.items}`).toBe(`{best} {open} {open} {open}`)
		end
	end)

	it(
		"fields the best 12 power cards of each suit, most stars first, and 4 of each move card (QA sweep, ECO-10)",
		function()
			local p = player()
			StationProgress.addCards(p, { a1 = 20, a2 = 5, a3 = 2, d1 = 40, sweep = 9, drain = 2 })
			local n: { [string]: number } = {}
			for _, kind in RumbleCampaign.deck(p) do
				n[kind] = (n[kind] or 0) + 1
			end
			expect(`{n.a3} {n.a2} {n.a1}`).toBe("2 5 5") -- 12 Attack cards: the ★★★ and ★★ first, ★ for the rest
			expect(n.d1).toBe(RumbleCampaign.DECK_SUIT)
			expect(n.u1).toBe(3) -- under 12: all of them
			expect(`{n.sweep} {n.drain} {n.double}`).toBe("4 2 nil")
			expect(p.cards.a1).toBe(23) -- the save keeps every card
			-- so one more ★ card no longer thins the deck
			local before = #RumbleCampaign.deck(p)
			StationProgress.addCards(p, { a1 = 1 })
			expect(#RumbleCampaign.deck(p)).toBe(before)
		end
	)

	it("fields every card of a small save, and starts a run with the campaign's options", function()
		local p = player()
		expect(table.concat(RumbleCampaign.deck(p), " ")).toBe("a1 a1 a1 d1 d1 d1 u1 u1 u1")
		StationProgress.addCards(p, { drain = 1, a3 = 2 })
		expect(table.concat(RumbleCampaign.deck(p), " ")).toBe("a1 a1 a1 a3 a3 d1 d1 d1 u1 u1 u1 drain")
		expect(#RumbleCampaign.deck(StationProgress.defaults(0))).toBe(0)
		local opts = RumbleCampaign.options(p, 1, 3, 100)
		expect(`{opts.stage} {opts.campaign} {opts.locked} {#(opts.deck :: { string })} {opts.resume}`).toBe(
			"1 true true 12 nil"
		)
		p.best = 10
		expect(RumbleCampaign.options(p, 2, 3, 100).locked).toBe(false)
		-- the battle it starts: the player's cards, foes by the battle's number
		local b = RumbleRules.new(StationProgress.fighters(p), nil, {}, 7, opts) :: RumbleRules.Battle
		expect(`{#b.deck} {b.campaign} {b.locked}`).toBe("12 true true")
	end)
end)

describe("RumbleCampaign: pay (decision 0167)", function()
	it("banks a won level's replay share of its battle's wave pay at once", function()
		local p = player(10)
		local coins, xp, samples = p.coins, p.xp, p.samples
		local _, replay = pays(15)
		local _, ok, _, paid = RumbleCampaign.bank(p, 2, 5, DAY)
		expect(ok).toBe(true)
		expect(`{(paid :: any).coins} {(paid :: any).xp} {(paid :: any).samples}`).toBe(table.concat(replay, " "))
		expect(`{p.coins - coins} {p.xp - xp} {p.samples - samples}`).toBe(table.concat(replay, " "))
		expect(replay[1]).toBe(math.floor(LevelRules.reward(15, 0) * LevelRules.REPLAY_PCT / 100))
		expect(`{p.best} {p.stars}`).toBe("10 ") -- nothing else counts until the boss falls
		expect(select(3, RumbleCampaign.bank(p, 3, 1, DAY))).toBe("closed")
		expect(select(3, RumbleCampaign.bank(p, 2, 11, DAY))).toBe("level")
		expect(select(3, RumbleCampaign.bank(p, 2, 0, DAY))).toBe("level")
		expect(`{p.coins - coins}`).toBe(`{replay[1]}`)
	end)

	it("says what a battle pays for the War Map: the banked share at the win, the rest when the boss falls", function()
		local p = player(10)
		local full, replay = pays(15)
		local now, rest = RumbleCampaign.pays(p, 15)
		expect(`{now.coins} {now.xp} {now.samples}`).toBe(table.concat(replay, " "))
		expect(`{rest.coins} {rest.xp} {rest.samples}`).toBe(
			`{full[1] - replay[1]} {full[2] - replay[2]} {full[3] - replay[3]}`
		)
		-- exactly what `bank` then pays, and the first battle's 40 coins are 16 and 24
		local _, _, _, banked = RumbleCampaign.bank(p, 2, 5, DAY)
		expect((banked :: any).coins).toBe(now.coins)
		local first, more = RumbleCampaign.pays(player(), 1)
		expect(`{first.coins} {more.coins}`).toBe("16 24")
		-- a battle cleared before: the replay share and nothing more
		now, rest = RumbleCampaign.pays(p, 7)
		expect(`{now.coins} {rest.coins} {rest.xp} {rest.samples}`).toBe(`{LevelRules.reward(7, 7)} 0 0 0`)
	end)

	it("moves training animals on by TRAIN_CUT for a banked win, not for a second win that day", function()
		local p = player(10)
		p.animals[1].at, p.animals[1].since = "treadmill", 10_000
		p.animals[2].at, p.animals[2].since = nil, nil
		local _, _, _, first = RumbleCampaign.bank(p, 2, 1, DAY)
		expect(`{p.animals[1].since} {p.animals[2].since} {(first :: any).train}`).toBe(
			`{10_000 - RumbleCampaign.TRAIN_CUT} nil {RumbleCampaign.TRAIN_CUT}`
		)
		local _, _, _, again = RumbleCampaign.bank(p, 2, 1, DAY)
		expect(`{p.animals[1].since} {(again :: any).train}`).toBe(`{10_000 - RumbleCampaign.TRAIN_CUT} nil`)
	end)

	it("banks a level once a day: a second win that day banks nothing and says so (QA sweep, ECO-5)", function()
		local p = player(10)
		local _, replay = pays(11)
		local _, _, _, first = RumbleCampaign.bank(p, 2, 1, DAY)
		local coins, xp, samples = p.coins, p.xp, p.samples
		expect(`{(first :: any).coins} {(first :: any).already}`).toBe(`{replay[1]} nil`)
		expect(RumbleCampaign.banked(p, 11, DAY)).toBe(true)
		-- backing out and winning level 1 again, as often as you like
		for _ = 1, 3 do
			local _, ok, _, again = RumbleCampaign.bank(p, 2, 1, DAY)
			expect(ok).toBe(true)
			expect(`{(again :: any).coins} {(again :: any).xp} {(again :: any).samples} {(again :: any).already}`).toBe(
				"0 0 0 true"
			)
		end
		expect(`{p.coins - coins} {p.xp - xp} {p.samples - samples}`).toBe("0 0 0")
		expect(#p.banked.list).toBe(1)
		-- each level of each region is its own: level 2 pays, and so does region 1's level 1
		expect((select(4, RumbleCampaign.bank(p, 2, 2, DAY)) :: any).coins).toBe(LevelRules.reward(12, 12))
		expect((select(4, RumbleCampaign.bank(p, 1, 1, DAY)) :: any).coins).toBe(LevelRules.reward(1, 1))
		expect(#p.banked.list).toBe(3)
		-- the next day it pays again, and yesterday's record is gone: the list cannot grow past a day's levels
		expect(RumbleCampaign.banked(p, 11, DAY + 1)).toBe(false)
		expect((select(4, RumbleCampaign.bank(p, 2, 1, DAY + 1)) :: any).coins).toBe(replay[1])
		expect(`{p.banked.day} {table.concat(p.banked.list, " ")}`).toBe(`{DAY + 1} 11`)
		-- the record is the save's: it holds through a write and a read
		expect((select(4, RumbleCampaign.bank(StationProgress.sanitize(p, 0), 2, 1, DAY + 1)) :: any).already).toBe(
			true
		)
	end)

	it("leaves a first clear whole when its levels were banked earlier that day", function()
		local p = player(10)
		for level = 1, 4 do -- a run lost at level 5 ...
			RumbleCampaign.bank(p, 2, level, DAY)
		end
		for level = 1, RumbleRules.LEVELS do -- ... and the run that clears the region, the same day
			RumbleCampaign.bank(p, 2, level, DAY)
		end
		RumbleCampaign.settle(p, 2, TWOS, Rng.seed(1, 2, 3))
		local all = 0
		for n = 11, 20 do
			all += LevelRules.reward(n, 0)
		end
		expect(p.coins).toBe(StationProgress.START_COINS + all) -- exactly ten first clears, no more
	end)

	it("banks and settles whatever the save's team is now: the battle is fought already (QA sweep, ECO-15)", function()
		local p = player(10)
		p.team, p.titan = {}, nil
		expect(select(2, RumbleCampaign.canStart(p, 2))).toBe("no_team")
		local _, ok, _, paid = RumbleCampaign.bank(p, 2, 10, DAY)
		expect(ok).toBe(true)
		expect((paid :: any).coins).toBe(LevelRules.reward(20, 20))
		local _, settled, _, got = RumbleCampaign.settle(p, 2, TWOS, Rng.seed(1, 2, 3))
		expect(settled).toBe(true)
		expect(`{(got :: any).first} {p.best}`).toBe("true 20")
		expect(select(3, RumbleCampaign.bank(p, 4, 1, DAY))).toBe("closed") -- (the stage is still checked)
	end)

	it("adds the Trophy Lodge to the coins, as a wave's pay does", function()
		local p = player()
		p.upgrades.lodge = 1
		local lodge = StationProgress.value(p, "lodge")
		expect(lodge > 100).toBe(true)
		local _, _, _, paid = RumbleCampaign.bank(p, 1, 4, DAY)
		expect((paid :: any).coins).toBe(LevelRules.reward(4, 4) * lodge // 100)
	end)

	it(
		"settles a region the first time its boss falls: the rest of the pay, the stars, the best, a chest of 3",
		function()
			local p = player(10)
			local want = { 0, 0, 0 }
			for level = 1, RumbleRules.LEVELS do
				local full, replay = pays(RumbleRules.number(2, level))
				RumbleCampaign.bank(p, 2, level, DAY)
				for k = 1, 3 do
					want[k] += full[k] - replay[k]
				end
			end
			local coins, xp, samples = p.coins, p.xp, p.samples
			local stars = { 1, 2, 3, 2, 2, 1, 3, 3, 2, 1 }
			local _, ok, _, got = RumbleCampaign.settle(p, 2, stars, Rng.seed(1, 2, 3))
			local s = got :: RumbleCampaign.Settled
			expect(ok).toBe(true)
			expect(s.first).toBe(true)
			expect(`{s.coins} {s.xp} {s.samples}`).toBe(table.concat(want, " "))
			expect(`{p.coins - coins} {p.xp - xp} {p.samples - samples}`).toBe(table.concat(want, " "))
			expect(p.best).toBe(20)
			expect(p.stars).toBe("00000000001232213321")
			expect(#s.cards).toBe(RumbleCampaign.CHEST.first)
			expect(#RumbleCampaign.deck(p)).toBe(9 + 3)
			-- in all, with what was banked, exactly ten first clears
			local all = 0
			for n = 11, 20 do
				all += LevelRules.reward(n, 0)
			end
			expect(p.coins).toBe(StationProgress.START_COINS + all)
		end
	)

	it("settles a replay with a chest of 1 and stars that are never lowered", function()
		local p = player(10)
		RumbleCampaign.settle(p, 2, { 1, 2, 3, 2, 2, 1, 3, 3, 2, 1 }, Rng.seed(1, 2, 3))
		local coins, xp, samples, deck = p.coins, p.xp, p.samples, #RumbleCampaign.deck(p)
		local _, ok, _, got = RumbleCampaign.settle(p, 2, { 3, 1, 1, 3, 2, 1, 1, 1, 3, 3 }, Rng.seed(4, 5, 6))
		local s = got :: RumbleCampaign.Settled
		expect(ok).toBe(true)
		expect(`{s.first} {s.coins} {s.xp} {s.samples} {#s.cards}`).toBe("false 0 0 0 1")
		expect(`{p.coins - coins} {p.xp - xp} {p.samples - samples}`).toBe("0 0 0")
		expect(p.best).toBe(20)
		expect(p.stars).toBe("00000000003233213333")
		expect(#RumbleCampaign.deck(p)).toBe(deck + 1)
	end)

	it("lets a chest of its own roll and keep the cards, and leaves the card combat's cards alone (P11c)", function()
		local p = player(10)
		local before = table.clone(p.cards)
		local asked: { string } = {}
		local chest: RumbleCampaign.Chest = {
			roll = function(stage, n, _rng)
				table.insert(asked, `{stage} {n}`)
				return { "x", "y", "z" }, Rng.seed(9)
			end,
			add = function(q, cards)
				table.insert(asked, table.concat(cards, ""))
				expect(q).toBe(p)
			end,
		}
		local _, ok, _, got, rng = RumbleCampaign.settle(p, 2, TWOS, Rng.seed(1, 2, 3), false, chest)
		expect(ok).toBe(true)
		expect(table.concat(asked, "|")).toBe("2 3|xyz") -- (the first clear's three, then kept)
		expect(table.concat((got :: RumbleCampaign.Settled).cards, "")).toBe("xyz")
		expect(rng).toBe(Rng.seed(9)) -- (the dice are the chest's)
		for _, kind in RumbleData.CARD_KINDS do
			expect(p.cards[kind]).toBe(before[kind])
		end
		expect(p.best).toBe(20) -- (the rest of the settling is the same)
		local _, _, _, again = RumbleCampaign.settle(p, 2, TWOS, Rng.seed(1, 2, 3), false, chest)
		expect(#asked).toBe(4)
		expect(asked[3]).toBe("2 1") -- (a replay's one card)
		expect((again :: RumbleCampaign.Settled).first).toBe(false)
	end)

	it("pays the first clear only of the battles a save had not cleared as waves", function()
		local p = player(14) -- waves 11 to 14 were cleared, and paid, in the real-time waves
		local want = 0
		for n = 15, 20 do
			want += LevelRules.reward(n, 0) - LevelRules.reward(n, n)
		end
		local _, _, _, got = RumbleCampaign.settle(p, 2, TWOS, Rng.seed(1))
		expect((got :: RumbleCampaign.Settled).first).toBe(true)
		expect((got :: RumbleCampaign.Settled).coins).toBe(want)
		-- region 1 is a replay for this save
		_, _, _, got = RumbleCampaign.settle(p, 1, TWOS, Rng.seed(1))
		expect(`{(got :: RumbleCampaign.Settled).first} {(got :: RumbleCampaign.Settled).coins}`).toBe("false 0")
	end)

	it("refuses a region that is closed, a stage that is none and stars that are not ten", function()
		local p = player()
		local before = p.coins
		expect(select(3, RumbleCampaign.settle(p, 2, TWOS, Rng.seed(1)))).toBe("closed")
		expect(select(3, RumbleCampaign.settle(p, 11, TWOS, Rng.seed(1)))).toBe("stage")
		expect(select(3, RumbleCampaign.settle(p, 1, { 3, 3, 3 }, Rng.seed(1)))).toBe("stars")
		expect(select(3, RumbleCampaign.settle(p, 1, nil :: any, Rng.seed(1)))).toBe("stars")
		expect(`{p.coins} {p.best} {p.stars} {#RumbleCampaign.deck(p)}`).toBe(`{before} 0  9`)
	end)

	it("gives the same settlement from the same save and rng, so the change may run twice", function()
		local function settled(): (Profile, RumbleCampaign.Settled, Rng.State)
			local p, _, _, got, rng = RumbleCampaign.settle(player(40), 5, TWOS, Rng.seed(8, 8, 8))
			return p, got :: RumbleCampaign.Settled, rng
		end
		local p, a, rngA = settled()
		local q, b, rngB = settled()
		expect(table.concat(a.cards, " ")).toBe(table.concat(b.cards, " "))
		expect(`{p.coins} {table.concat(RumbleCampaign.deck(p), " ")}`).toBe(
			`{q.coins} {table.concat(RumbleCampaign.deck(q), " ")}`
		)
		expect(rngA).toBe(rngB)
		expect(rngA ~= Rng.seed(8, 8, 8)).toBe(true) -- the server's rng moves on
	end)
end)

describe("RumbleCampaign: a boss's chest (decision 0167)", function()
	it("holds ★ in region 1, ★★ from region 2, move cards from region 3 and ★★★ from region 5", function()
		local function held(stage: number): string
			local out = {}
			local holds = RumbleCampaign.holds(stage)
			for _, kind in RumbleRules.CARD_KINDS do
				if holds[kind] > 0 then
					table.insert(out, kind)
				end
			end
			return table.concat(out, " ")
		end
		expect(held(1)).toBe("a1 d1 u1")
		expect(held(2)).toBe("a1 a2 d1 d2 u1 u2")
		expect(held(3)).toBe("a1 a2 d1 d2 u1 u2 sweep double drain")
		expect(held(4)).toBe(held(3))
		expect(held(5)).toBe(table.concat(RumbleRules.CARD_KINDS, " "))
		expect(held(10)).toBe(held(5))
	end)

	it("rolls only kinds its region holds, every one of them in time, the rarer the fewer", function()
		for _, stage in { 1, 2, 3, 5, 10 } do
			local holds, seen = RumbleCampaign.holds(stage), {}
			local cards, rng = RumbleCampaign.chest(stage, 3000, Rng.seed(stage, 6))
			expect(#cards).toBe(3000)
			expect(rng ~= Rng.seed(stage, 6)).toBe(true)
			for _, kind in cards do
				expect(holds[kind] > 0).toBe(true)
				seen[kind] = (seen[kind] or 0) + 1
			end
			for _, kind in RumbleRules.CARD_KINDS do
				expect(`{stage} {kind} {seen[kind] ~= nil}`).toBe(`{stage} {kind} {holds[kind] > 0}`)
			end
			if stage >= 5 then
				expect(seen.a1 > seen.a2 and seen.a2 > seen.a3).toBe(true)
			end
		end
		local a = RumbleCampaign.chest(5, 3, Rng.seed(1, 2))
		local b = RumbleCampaign.chest(5, 3, Rng.seed(1, 2))
		expect(table.concat(a, " ")).toBe(table.concat(b, " "))
	end)

	it("never fills a save past MAX_CARDS of a kind", function()
		local p = player()
		p.cards.a1, p.cards.d1, p.cards.u1 = 99, 99, 99
		RumbleCampaign.settle(p, 1, TWOS, Rng.seed(3))
		expect(`{p.cards.a1} {p.cards.d1} {p.cards.u1}`).toBe("99 99 99")
	end)
end)

describe("RumbleCampaign: the kept run (decision 0167)", function()
	local function started(p: Profile, stage: number): RumbleRules.Battle
		local team = StationProgress.fighters(p)
		return RumbleRules.new(team, nil, {}, 4242, RumbleCampaign.options(p, stage, #team, 1000)) :: RumbleRules.Battle
	end

	it("keeps a level's start for an hour and resumes it for the same region and team size", function()
		local p = player(10)
		local b = started(p, 2)
		b.team[1].hp = 5
		b.points, b.sets, b.stars[1], b.phase, b.offer = 40, 3, 2, "pick", { b.deck[1] }
		for _, c in b.hand do -- (offer a card that is not in the hand)
			if c.id == b.offer[1].id then
				b.offer = { b.deck[9] }
			end
		end
		RumbleRules.pick(b, { b.offer[1].id })
		RumbleCampaign.keep(p, RumbleRules.snapshot(b), 1000)
		expect((p.run :: StationProgress.Run).at).toBe(1000)
		expect(RumbleCampaign.kept(p, 2, 3, 1000 + StationProgress.RUN_SECONDS) ~= nil).toBe(true)
		expect(RumbleCampaign.kept(p, 2, 3, 1001 + StationProgress.RUN_SECONDS)).toBeNil() -- after the hour
		expect(RumbleCampaign.kept(p, 1, 3, 1000)).toBeNil() -- another region
		expect(RumbleCampaign.kept(p, 2, 4, 1000)).toBeNil() -- a team of another size
		-- through a save and back, then on with the run
		local q = StationProgress.sanitize(p, 2000)
		local team = StationProgress.fighters(q)
		local opts = RumbleCampaign.options(q, 2, #team, 2000)
		expect(opts.resume ~= nil).toBe(true)
		local back = RumbleRules.new(team, nil, {}, 1, opts) :: RumbleRules.Battle
		expect(`{back.stage} {back.level} {back.points} {back.sets} {#back.hand}`).toBe("2 2 40 3 5")
		expect(back.team[1].hp).toBe(b.team[1].hp)
		expect(table.concat(back.stars, "")).toBe("2")
		expect(#back.waves).toBe(#b.waves) -- (dealt afresh from the new seed: QA sweep, SRV-6)
		-- too late, the same call starts the region from level 1
		opts = RumbleCampaign.options(q, 2, #team, 2000 + StationProgress.RUN_SECONDS)
		expect(opts.resume).toBeNil()
		expect((RumbleRules.new(team, nil, {}, 1, opts) :: RumbleRules.Battle).level).toBe(1)
	end)

	it("keeps the next level for a player who leaves on the card pick, and nothing after a loss or the boss", function()
		local p = player(10)
		local b = started(p, 2)
		local first = RumbleCampaign.left(b) :: RumbleRules.Snapshot -- mid-level: the level as it began
		expect(`{first.level} {#first.stars} {first == RumbleRules.snapshot(b)}`).toBe("1 0 true")
		b.phase = "dodge"
		expect(RumbleCampaign.left(b)).toBe(first)
		-- the level is won and banked, and the player leaves before picking: the first card offered is taken
		b.stars[1], b.phase, b.offer = 3, "pick", { b.deck[9], b.deck[8] }
		local hand = #b.hand
		local snap = RumbleCampaign.left(b) :: RumbleRules.Snapshot
		expect(`{snap.level} {table.concat(snap.stars, "")} {#snap.hand} {b.phase}`).toBe(`2 3 {hand + 1} plan`)
		expect(snap.hand[#snap.hand]).toBe(RumbleRules.kindOf(b.deck[9]))
		RumbleCampaign.keep(p, snap, 1000)
		expect((RumbleCampaign.kept(p, 2, 3, 1000) :: RumbleRules.Snapshot).level).toBe(2)
		-- an empty offer (the hand holds the deck) goes on too
		b.stars[2], b.phase, b.offer = 1, "pick", {}
		expect((RumbleCampaign.left(b) :: RumbleRules.Snapshot).level).toBe(3)
		for _, phase in { "lost", "cleared" } do
			b.phase = phase
			expect(RumbleCampaign.left(b)).toBeNil()
		end
	end)

	it("keeps a run lost to the boss once, the team rested, and drops any other loss (QA sweep, ECO-9)", function()
		local p = player()
		local b = started(p, 1)
		local _, kept = RumbleCampaign.lost(p, RumbleRules.snapshot(b), 1000) -- lost before the boss
		expect(`{kept} {p.run == nil}`).toBe("false true")
		local boss = table.clone(RumbleRules.snapshot(b))
		boss.level, boss.stars, boss.hp = RumbleRules.LEVELS, table.create(RumbleRules.LEVELS - 1, 2), { 0.2, 0, 0.5 }
		_, kept = RumbleCampaign.lost(p, boss, 1000)
		expect(kept).toBe(true)
		local q = StationProgress.sanitize(p, 1500) -- through a save
		local run = q.run :: StationProgress.Run
		expect(`{run.level} {run.retry} {table.concat(run.hp, " ")} {run.at}`).toBe(
			`{RumbleRules.LEVELS} true 1 1 1 1000`
		)
		-- resumed, the battle carries the mark: the second loss ends the run
		local team = StationProgress.fighters(q)
		local again = RumbleRules.new(team, nil, {}, 7, RumbleCampaign.options(q, 1, #team, 1500)) :: RumbleRules.Battle
		expect(`{again.level} {RumbleRules.snapshot(again).retry}`).toBe(`{RumbleRules.LEVELS} true`)
		_, kept = RumbleCampaign.lost(q, RumbleRules.snapshot(again), 1600)
		expect(`{kept} {q.run == nil}`).toBe("false true")
	end)

	-- ECO-9's child: every animal's heaviest move it can pay for on the first standing foe, every second press missed and the
	-- others Good, two dodges in three missed and the third Good; it takes the first card offered and never plays
	-- one. The teams are what the starter eggs hold. 44 of 100 cleared region 1 before the boss could be tried again.
	it("lets a badly pressing new player clear region 1 at least 8 times in 10 (QA sweep, PLAY-32, ECO-9)", function()
		local rng, wins, teams = Rng.seed(11, 22, 33), 0, 50
		for seed = 1, teams do
			local animals
			animals, rng = StationIntro.starters(rng)
			local p = StationProgress.defaults(0)
			StationProgress.addCards(p, StationProgress.STARTER_CARDS)
			local pressed, dodged = seed, seed
			local b: RumbleRules.Battle
			for _ = 1, 2 do -- the run, and the boss once more when it is lost there
				b =
					RumbleRules.new(animals, nil, {}, seed * 7717, RumbleCampaign.options(p, 1, #animals, 0)) :: RumbleRules.Battle
				for _ = 1, 3000 do
					if b.phase == "plan" then
						local target = 1
						while b.foes[target].hp <= 0 do
							target += 1
						end
						local acts, left = {}, b.stamina
						for i, u in b.team do
							if u.hp > 0 then
								local move, moves = 4, RumbleRules.MOVES[u.role]
								while move > 1 and (moves[move].cost > left or moves[move].heal) do
									move -= 1
								end
								left -= moves[move].cost
								table.insert(acts, { unit = i, kind = "move", move = move, target = target })
							end
						end
						local grades = {}
						for _, seg in RumbleRules.presses(b, { acts = acts }) do
							for _ = 1, #seg.presses do
								pressed += 1
								table.insert(grades, if pressed % 2 == 0 then "miss" else "good")
							end
						end
						RumbleRules.resolve(b, { acts = acts }, { p = grades })
					elseif b.phase == "dodge" then
						local grades = {}
						for k = 1, #b.dodges do
							dodged += 1
							grades[k] = if dodged % 3 == 0 then "good" else "miss"
						end
						RumbleRules.dodge(b, grades)
					elseif b.phase == "pick" then
						RumbleRules.pick(b, if b.offer[1] then { b.offer[1].id } else {})
					else
						break
					end
				end
				if b.phase ~= "lost" or not select(2, RumbleCampaign.lost(p, RumbleRules.snapshot(b), 0)) then
					break
				end
			end
			wins += if b.phase == "cleared" then 1 else 0
		end
		expect(wins >= teams * 0.8).toBe(true)
	end)

	it("drops the run on backing out, and when the boss falls", function()
		local p = player(10)
		RumbleCampaign.keep(p, RumbleRules.snapshot(started(p, 2)), 1000)
		expect(p.run ~= nil).toBe(true)
		RumbleCampaign.drop(p)
		expect(p.run).toBeNil()
		expect(RumbleCampaign.kept(p, 2, 3, 1000)).toBeNil()
		RumbleCampaign.keep(p, RumbleRules.snapshot(started(p, 2)), 1000)
		RumbleCampaign.settle(p, 2, TWOS, Rng.seed(1))
		expect(p.run).toBeNil()
	end)
end)

-- Prices against what fighting pays (QA sweep, ECO-3; SHANNON, 2026-12-09: "Lower prices to fit 100 battles"). A
-- replay of a region is its ten levels' replay shares, which a save banks once a day.
describe("RumbleCampaign: prices fit the campaign's 100 battles (decision 0168, batch 6)", function()
	local function replay(region: number): number
		local sum = 0
		for level = 1, RumbleRules.LEVELS do
			local n = RumbleRules.number(region, level)
			sum += LevelRules.reward(n, n)
		end
		return sum
	end

	it(
		"prices the egg a region's boss opens at 5 to 10 replays of that region, and no egg in reach above 10",
		function()
			local dearest: { [number]: number } = {}
			local last, met = 0, 0
			for _, e in StationConfig.EGGS do
				local wave = e.wave
				if wave and wave <= RumbleRules.number(#RumbleRules.STAGES, RumbleRules.LEVELS) then
					local region = math.ceil(wave / RumbleRules.LEVELS)
					local replays = e.price / replay(region)
					expect(`{e.id} {replays <= 10}`).toBe(`{e.id} true`)
					if not e.gamble then -- (the Golden Egg is no rung of the ladder)
						expect(`{e.id} {e.price > last}`).toBe(`{e.id} true`)
						last, met = e.price, met + 1
						dearest[region] = math.max(dearest[region] or 0, replays)
					end
				end
			end
			expect(met).toBe(8) -- Safari, Dusk, Oasis, Ivory, Legend, Mythic, Divine, Celestial (the Wild Egg has no boss)
			for region, replays in dearest do
				expect(`{region} {replays >= 5}`).toBe(`{region} true`)
			end
		end
	)

	-- QA sweep, ECO-7 and SRV-18: the Mythic, Divine and Celestial Eggs opened at waves 140 to 230, past the campaign's
	-- last battle, and the Wild, Golden and Safari Eggs all opened with the Region 1 boss.
	it("opens every egg that holds an animal inside the campaign, the Wild Egg from the start", function()
		local last = RumbleRules.number(#RumbleRules.STAGES, RumbleRules.LEVELS)
		local opens = {}
		for _, e in StationConfig.EGGS do
			if #e.odds + #e.rare > 0 then
				expect(`{e.id} {e.wave == nil or e.wave <= last}`).toBe(`{e.id} true`)
			end
			if not e.gamble then
				table.insert(opens, `{e.id} {if e.wave then e.wave // RumbleRules.LEVELS else 0}`)
			end
		end
		expect(table.concat(opens, ", ")).toBe(
			"meadow 0, wild 0, safari 1, dusk 2, oasis 3, ivory 4, legend 5, mythic 6, divine 8, celestial 10, crown 26"
		)
	end)

	it(
		"prices a building's level k against a replay of region 2k - 1: the Brooder's 5 to 10, none over three Brooders",
		function()
			local brooder = StationConfig.upgrade("brooder") :: StationConfig.Upgrade
			for k, level in brooder.levels do
				local replays = level.coins / replay(2 * k - 1)
				expect(`{k} {replays >= 5 and replays <= 10}`).toBe(`{k} true`)
			end
			for _, u in StationConfig.UPGRADES do
				for k, level in u.levels do
					-- (the Windmill's price buys coins an hour: it is priced by how soon it pays itself back)
					local fits = u.id == "windmill" or level.coins <= 3 * brooder.levels[k].coins
					expect(`{u.id} {k} {fits}`).toBe(`{u.id} {k} true`)
					expect(`{u.id} {k} {k == 1 or level.coins > u.levels[k - 1].coins}`).toBe(`{u.id} {k} true`)
				end
			end
		end
	)
end)

describe("RumbleCampaign: the daily bounty (decision 0174)", function()
	-- 20797 % 5 = 2 and 20797 % 3 = 1: level 6, Fury
	it("sets the day's level and twist at the highest region the player can start", function()
		local o = RumbleCampaign.bounty(player(25), DAY)
		local b = o.bounty :: RumbleRules.Bounty
		expect(`{o.stage} {b.level} {b.twist} {b.day} {o.resume}`).toBe(`3 6 fury {DAY} nil`)
		expect(RumbleCampaign.bounty(player(300), DAY).stage).toBe(10)
		local levels, twists = {}, {}
		for day = DAY, DAY + 14 do
			local d = RumbleCampaign.bounty(player(), day).bounty :: RumbleRules.Bounty
			expect(d.level >= 4 and d.level < RumbleRules.LEVELS).toBe(true) -- never the boss's
			levels[d.level], twists[d.twist] = true, RumbleRules.TWISTS[d.twist] ~= nil
		end
		expect(levels[4] and levels[8] and twists.iron and twists.fury and twists.drought).toBe(true)
	end)

	it("is one level under its twist, cleared when its last wave falls", function()
		local team = StationProgress.fighters(player(25))
		local function open(day: number): RumbleRules.Battle
			return RumbleRules.new(team, nil, {}, 7, RumbleCampaign.bounty(player(25), day)) :: RumbleRules.Battle
		end
		local function plain(day: number): RumbleRules.Battle
			local o = RumbleCampaign.bounty(player(25), day)
			o.bounty = { day = day, level = (o.bounty :: RumbleRules.Bounty).level, twist = "none" }
			return RumbleRules.new(team, nil, {}, 7, o) :: RumbleRules.Battle
		end
		-- DAY + 2 is Iron Legion's (health), DAY Fury's (hits), DAY + 1 Drought's (stamina)
		local iron, was = open(DAY + 2), plain(DAY + 2)
		expect(math.abs(iron.foes[1].maxHp - was.foes[1].maxHp * 1.5) <= 1).toBe(true)
		expect(iron.foes[1].dmg).toBe(was.foes[1].dmg)
		local fury, calm = open(DAY), plain(DAY)
		expect(math.abs(fury.foes[1].dmg - calm.foes[1].dmg * 1.4) <= 1).toBe(true)
		expect(`{open(DAY + 1).gain} {plain(DAY + 1).gain >= 2}`).toBe("1 true")

		local b = open(DAY)
		expect(`{b.level} {b.phase}`).toBe("6 plan")
		for _ = 1, 10 do -- a turn a wave: one foe left standing, and the team's Swipes fell it
			if b.phase ~= "plan" then
				break
			end
			for i, f in b.foes do
				f.hp = if i == 1 then 1 else 0
			end
			local acts = {}
			for i in b.team do
				table.insert(acts, { unit = i, kind = "move", move = 1, target = 1 })
			end
			local plan: RumbleRules.Plan = { acts = acts }
			local grades = {}
			for _, seg in RumbleRules.presses(b, plan) do
				for _ = 1, #seg.presses do
					table.insert(grades, "perfect")
				end
			end
			expect(RumbleRules.resolve(b, plan, { p = grades }) ~= nil).toBe(true)
		end
		expect(`{b.level} {b.phase} {#b.offer}`).toBe("6 cleared 0") -- no card pick, no next level
	end)

	it("pays once a day and leaves the campaign alone", function()
		local p = player(25)
		p.animals[1].at, p.animals[1].since = "treadmill", 10_000
		p.run = { stage = 3, level = 7, hp = { 1, 1, 1 }, at = 50 } :: any
		local bounty = RumbleCampaign.bounty(p, DAY).bounty :: RumbleRules.Bounty
		local first = pays(26) -- region 3's level 6
		local before = {
			coins = p.coins,
			xp = p.xp,
			cards = 0,
		}
		for _, n in p.cards do
			before.cards += n
		end
		local _, ok, _, prize = RumbleCampaign.claim(p, 3, bounty, Rng.seed(1, 2, 3))
		expect(ok).toBe(true)
		local got = prize :: RumbleCampaign.Prize
		expect(`{got.coins} {got.xp} {got.train}`).toBe(`{3 * first[1]} {first[2]} {RumbleCampaign.TRAIN_CUT}`)
		expect(RumbleRules.ofKind(got.card) ~= nil and RumbleRules.MOVE_CARDS[got.card] == nil).toBe(true)
		local cards = 0
		for _, n in p.cards do
			cards += n
		end
		expect(`{p.coins - before.coins} {p.xp - before.xp} {cards - before.cards}`).toBe(`{got.coins} {got.xp} 1`)
		expect(p.animals[1].since).toBe(10_000 - RumbleCampaign.TRAIN_CUT)
		expect(`{p.best} {p.won} {p.stars} {#p.banked.list} {(p.run :: any).level}`).toBe("25 0  0 7")

		expect(RumbleCampaign.claimed(p, DAY)).toBe(true)
		expect(select(3, RumbleCampaign.claim(p, 3, bounty, Rng.seed(1, 2, 3)))).toBe("claimed")
		expect(p.coins - before.coins).toBe(got.coins)
		expect(RumbleCampaign.claimed(p, DAY + 1)).toBe(false)
		local tomorrow = RumbleCampaign.bounty(p, DAY + 1).bounty :: RumbleRules.Bounty
		expect(select(2, RumbleCampaign.claim(p, 3, tomorrow, Rng.seed(1, 2, 3)))).toBe(true)
		expect(select(3, RumbleCampaign.claim(p, 5, tomorrow, Rng.seed(1, 2, 3)))).toBe("closed")
	end)

	it("never rolls a move card, though the region's chest holds them", function()
		local rng = Rng.seed(1, 2, 3)
		local cards
		cards, rng = RumbleCampaign.chest(10, 200, rng, true)
		for _, kind in cards do
			expect(RumbleRules.MOVE_CARDS[kind]).toBeNil()
		end
	end)

	it("keeps the claimed day through a write and a read", function()
		local p = player()
		expect(StationProgress.sanitize(p, 0).bounty).toBe(0)
		p.bounty = DAY
		expect(StationProgress.sanitize(p, 0).bounty).toBe(DAY)
		expect(StationProgress.public(p).bounty).toBe(DAY) -- (the War Map reads it)
		for _, junk in { -1, 1.5e12, "today" :: any, 0 / 0 } do
			p.bounty = junk
			local back = StationProgress.sanitize(p, 0).bounty
			expect(back >= 0 and back <= 1e7).toBe(true)
		end
	end)
end)

describe("RumbleCampaign: a friend in the server and the next reward (decision 0175)", function()
	it("pays a tenth more coins and XP, rounded up, and samples as before", function()
		for n, more in { [0] = 0, [1] = 2, [10] = 11, [11] = 13, [100] = 110 } do
			expect(StationProgress.friendly(n, true)).toBe(more)
			expect(StationProgress.friendly(n, false)).toBe(n)
		end
		local plain, rest = RumbleCampaign.pays(player(), 10)
		local more, moreRest = RumbleCampaign.pays(player(), 10, true)
		expect(more.coins).toBe(StationProgress.friendly(plain.coins, true))
		expect(more.xp).toBe(StationProgress.friendly(plain.xp, true))
		expect(more.samples).toBe(plain.samples)
		expect(moreRest.coins > rest.coins).toBe(true)
	end)

	it("reaches the save through a banked level, a boss and a bounty", function()
		local alone = select(4, RumbleCampaign.bank(player(), 1, 3, DAY)) :: RumbleCampaign.Pay
		local p, _, _, got = RumbleCampaign.bank(player(), 1, 3, DAY, true)
		expect((got :: RumbleCampaign.Pay).coins).toBe(StationProgress.friendly(alone.coins, true))
		expect(p.coins - player().coins).toBe((got :: RumbleCampaign.Pay).coins)

		local _, _, _, out = RumbleCampaign.settle(player(), 1, TWOS, Rng.seed(1, 2, 3))
		local _, _, _, friends = RumbleCampaign.settle(player(), 1, TWOS, Rng.seed(1, 2, 3), true)
		expect((friends :: any).coins > (out :: any).coins).toBe(true)

		local bounty = RumbleCampaign.bounty(player(), DAY).bounty :: RumbleRules.Bounty
		local _, _, _, one = RumbleCampaign.claim(player(), 1, bounty, Rng.seed(1, 2, 3))
		local _, _, _, two = RumbleCampaign.claim(player(), 1, bounty, Rng.seed(1, 2, 3), true)
		expect((two :: any).coins).toBe(StationProgress.friendly((one :: any).coins, true))
		expect((two :: any).xp).toBe(StationProgress.friendly((one :: any).xp, true))
	end)

	it("counts the wins to the boss and the cards in its chest", function()
		local wins, cards = RumbleCampaign.ahead(player(), 3, 0)
		expect(wins).toBe(RumbleRules.LEVELS)
		expect(cards).toBe(RumbleCampaign.CHEST.first)
		local all = player(10 * #RumbleRules.STAGES)
		expect(select(2, RumbleCampaign.ahead(all, 3, 0))).toBe(RumbleCampaign.CHEST.replay)
		local p = player()
		p.run = { stage = 1, level = 9, hp = { 1, 1, 1 }, at = 0 } :: any
		expect(RumbleCampaign.ahead(p, 3, 0)).toBe(2)
	end)
end)

describe("RumbleCampaign: the weekly tower (decision 0179)", function()
	it("opens after region 1's boss, and climbs from the region under the highest open", function()
		expect(RumbleCampaign.towerOpen(player(9))).toBeFalsy()
		expect(RumbleCampaign.towerOpen(player(10))).toBeTruthy()
		expect(RumbleCampaign.tower(player(10)).stage).toBe(1)
		expect(RumbleCampaign.tower(player(25)).stage).toBe(2)
		expect(RumbleCampaign.tower(player(25)).tower).toBe(true)
	end)

	it("pays each fifth floor once a week, keeping the week's best through a save", function()
		local p = player(25)
		expect(RumbleCampaign.climbed(p, 4, 100)).toBe(0)
		local coins = p.coins
		local five = RumbleCampaign.climbed(p, 5, 100)
		expect(five > 0).toBeTruthy()
		expect(p.coins).toBe(coins + five)
		expect(RumbleCampaign.climbed(p, 5, 100)).toBe(0)
		RumbleCampaign.climbed(p, 3, 100) -- a shorter climb takes nothing back
		expect((p.tower :: any).best).toBe(5)
		expect((StationProgress.sanitize(p, 0).tower :: any).best).toBe(5)
		expect(RumbleCampaign.climbed(p, 5, 101)).toBe(five) -- a new week
	end)

	it("turns its week over on Monday", function()
		-- day 0 was Thursday 1 January 1970, day 4 the first Monday
		expect(RumbleCampaign.week(3)).toBe(RumbleCampaign.week(0))
		expect(RumbleCampaign.week(4)).toBe(RumbleCampaign.week(0) + 1)
	end)
end)
