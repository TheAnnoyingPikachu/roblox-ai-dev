--!strict
local T = require("./framework")
local BroodGames = require("../src/shared/BroodGames")
local StationConfig = require("../src/shared/StationConfig")
local StationProgress = require("../src/shared/StationProgress")

local describe, it, expect = T.describe, T.it, T.expect

local NOW = 1794787200

type Input = { t: number, v: number }

-- The inputs of a player who taps every roll's side `off` seconds from the roll.
local function player(seed: number, off: number, skip: ((number) -> boolean)?): { Input }
	local out: { Input } = {}
	for i, w in BroodGames.new(seed).wobbles do
		if not (skip and skip(i)) then
			table.insert(out, { t = math.floor((w.at + off) * 100 + 0.5) / 100, v = w.side })
		end
	end
	return out
end

local function run(seed: number, inputs: { Input }): BroodGames.Play
	return BroodGames.replay(seed, BroodGames.encode(inputs)) :: BroodGames.Play
end

-- A profile with one egg hatching since `since`, the Hatchery at its first level.
local function held(egg: string, since: number?, warm: number?, tended: number?): StationProgress.Profile
	local p = StationProgress.defaults(NOW)
	p.eggs = { { egg = egg, since = since, animal = { s = "lion", v = "base" } :: any, warm = warm, tended = tended } }
	return p
end

describe("BroodGames", function()
	it("makes the same course from a seed, with every roll in time and never three the same way in a row", function()
		for seed = 1, 60 do
			local a, b = BroodGames.new(seed), BroodGames.new(seed)
			expect(#a.wobbles).toBe(BroodGames.WOBBLES)
			for i, w in a.wobbles do
				expect(w.at).toBe(b.wobbles[i].at)
				expect(w.side).toBe(b.wobbles[i].side)
				expect(w.side == 1 or w.side == 2).toBeTruthy()
				if i > 1 then
					local gap = w.at - a.wobbles[i - 1].at
					expect(gap >= 1.24 and gap <= 1.76).toBeTruthy()
				end
				if i > 2 then
					expect(w.side == a.wobbles[i - 1].side and w.side == a.wobbles[i - 2].side).toBe(false)
				end
			end
			expect(a.length > a.wobbles[#a.wobbles].at + BroodGames.WINDOW).toBeTruthy()
		end
		expect(BroodGames.new(1).wobbles[3].at ~= BroodGames.new(2).wobbles[3].at).toBeTruthy()
	end)

	it(
		"grades a player who taps every roll's side on the beat as perfect, and one who never taps as nothing",
		function()
			for seed = 1, 20 do
				expect(BroodGames.score(run(seed, player(seed, 0)))).toBe(1)
				expect(BroodGames.grade(BroodGames.score(run(seed, player(seed, 0)))).warm).toBe(0.1)
				expect(BroodGames.score(run(seed, {}))).toBe(0)
				expect(BroodGames.grade(0).warm).toBe(0)
			end
		end
	)

	it("pays a late or early tap less than a snug one, and nothing outside the window", function()
		local snug = BroodGames.score(run(3, player(3, 0.1)))
		local loose = BroodGames.score(run(3, player(3, 0.3)))
		local early = BroodGames.score(run(3, player(3, -0.3)))
		expect(snug).toBe(1)
		expect(math.abs(loose - BroodGames.SNUG_POINTS) < 1e-9).toBeTruthy()
		expect(math.abs(early - BroodGames.SNUG_POINTS) < 1e-9).toBeTruthy()
		expect(BroodGames.score(run(3, player(3, 0.5)))).toBe(0) -- after the window
		expect(BroodGames.score(run(3, player(3, -0.5)))).toBe(0) -- before it
	end)

	it("counts a tap on the wrong side as a missed roll, and stray taps against the score", function()
		local g = BroodGames.new(5)
		local first = g.wobbles[1]
		BroodGames.input(g, first.at, 3 - first.side)
		expect(g.wobbles[1].done).toBe(true)
		expect(g.points).toBe(0)
		BroodGames.input(g, first.at + 0.01, first.side) -- the roll is gone: this one is no roll's
		expect(g.strays).toBe(1)
		-- spamming both sides on every roll cannot reach what playing it can
		local spam: { Input } = {}
		for _, w in BroodGames.new(5).wobbles do
			table.insert(spam, { t = w.at - 0.05, v = 1 })
			table.insert(spam, { t = w.at, v = 2 })
		end
		local spammed = BroodGames.score(run(5, spam))
		expect(spammed < 0.7).toBeTruthy()
	end)

	it("a player who misses a few rolls lands in the middle grades", function()
		local seed = 11
		local some = BroodGames.score(run(
			seed,
			player(seed, 0.1, function(i)
				return i % 3 == 0
			end)
		))
		expect(some > 0.6 and some < 0.7).toBeTruthy()
		expect(BroodGames.grade(some).name).toBe("Good")
	end)

	-- the server replays a whole course at once; the screen steps it frame by frame
	it("is the same whether it is stepped by frame or replayed at once", function()
		for seed = 1, 10 do
			local inputs = player(seed, 0.12, function(i)
				return i % 4 == 0
			end)
			local live = BroodGames.new(seed)
			local at = 1
			for frame = 1, math.floor(live.length * 60) + 5 do
				local t = frame / 60
				while inputs[at] and inputs[at].t <= t do
					BroodGames.input(live, inputs[at].t, inputs[at].v)
					at += 1
				end
				BroodGames.advance(live, t)
			end
			local replayed = run(seed, inputs)
			expect(replayed.points).toBe(live.points)
			expect(replayed.strays).toBe(live.strays)
			expect(replayed.got).toBe(live.got)
			expect(live.over).toBe(true)
			expect(replayed.endedAt).toBe(live.endedAt)
		end
	end)

	it("refuses inputs no screen could have sent", function()
		local len = math.floor(BroodGames.new(1).length * 100)
		for _, sent in
			{
				"nonsense",
				"100:3",
				"100:0",
				"200:1,100:2",
				"100:1,",
				`{len + 1}:1`,
				string.rep("1:1,", BroodGames.MAX_INPUTS) .. "1:1",
			}
		do
			expect(BroodGames.replay(1, sent)).toBeNil()
		end
		expect(BroodGames.replay(1, "100:1,100:2")).toBeTruthy()
		expect(BroodGames.replay(1, `{len}:1`)).toBeTruthy()
	end)

	it("only ever takes a share of the hatch time, from an egg that is hatching, once in a while", function()
		local p = held("safari", NOW - 60)
		local _, ok, code = StationProgress.brood(held("safari", nil), 1, 0.1, NOW)
		expect(ok).toBe(false)
		expect(code).toBe("brood_egg")
		_, ok, code = StationProgress.brood(p, 2, 0.1, NOW)
		expect(code).toBe("brood_egg")
		local quick = held("meadow", NOW)
		quick.eggs[1].quick = true
		_, ok, code = StationProgress.brood(quick, 1, 0.1, NOW)
		expect(code).toBe("brood_quick")
		_, ok, code = StationProgress.brood(held("meadow", NOW - 100000), 1, 0.1, NOW)
		expect(code).toBe("brood_ready")
		local q, took
		q, ok, code, took = StationProgress.brood(p, 1, 0.1, NOW)
		expect(ok).toBe(true)
		expect(took).toBe(0.1)
		expect(q.eggs[1].warm).toBe(0.1)
		expect(q.eggs[1].tended).toBe(NOW)
		_, ok, code = StationProgress.brood(q, 1, 0.1, NOW + StationProgress.BROOD_EVERY - 1)
		expect(code).toBe("brood_wait")
		_, ok, code, took = StationProgress.brood(q, 1, 0.1, NOW + StationProgress.BROOD_EVERY)
		expect(ok).toBe(true)
		expect(math.abs(took - 0.1) < 1e-9).toBeTruthy()
		-- asking only (warm 0) changes nothing
		local r = held("safari", NOW - 60)
		StationProgress.brood(r, 1, 0, NOW)
		expect(r.eggs[1].warm).toBeNil()
		expect(r.eggs[1].tended).toBeNil()
	end)

	it("stops at the cap, and a run that earns nothing does not start the wait", function()
		local p = held("safari", NOW - 60, 0.25)
		local q, ok, _, took = StationProgress.brood(p, 1, 0.1, NOW)
		expect(ok).toBe(true)
		expect(math.abs(took - 0.05) < 1e-9).toBeTruthy()
		expect(q.eggs[1].warm).toBe(StationProgress.BROOD_CAP)
		local _, full, code = StationProgress.brood(q, 1, 0.1, NOW + StationProgress.BROOD_EVERY)
		expect(full).toBe(false)
		expect(code).toBe("brood_full")
		local none = held("safari", NOW - 60)
		local after = StationProgress.brood(none, 1, 0, NOW)
		expect(after.eggs[1].tended).toBeNil()
	end)

	it("hatches an egg that share sooner, through the Brooder and a boost", function()
		local egg = StationConfig.egg("safari") :: StationConfig.Egg
		local base = held("safari", NOW)
		local full = StationProgress.hatchSeconds(base, egg)
		expect(StationProgress.dueAt(base, base.eggs[1])).toBe(NOW + full)
		local warm = held("safari", NOW, 0.1)
		expect(StationProgress.dueAt(warm, warm.eggs[1])).toBe(NOW + math.ceil(full * 0.9))
		-- the Brooder quickens the rest of the wait the same share
		local brooder = held("safari", NOW, 0.1)
		brooder.upgrades.brooder = 5
		local fast = StationProgress.hatchSeconds(brooder, egg)
		expect(StationProgress.dueAt(brooder, brooder.eggs[1])).toBe(NOW + math.ceil(fast * 0.9))
		-- a boost over the whole wait halves what is left, warm or not
		local boosted = held("safari", NOW, 0.1)
		boosted.boosts.hatch = { { from = NOW - 10, to = NOW + 10 * full } }
		expect(StationProgress.dueAt(boosted, boosted.eggs[1])).toBe(NOW + math.ceil(math.ceil(full * 0.9) / 2))
		-- the cap holds even for a save that carries more
		local greedy = held("safari", NOW, 0.9)
		expect(StationProgress.dueAt(greedy, greedy.eggs[1])).toBe(NOW + math.ceil(full * 0.7))
		-- a starter egg is as it was
		local starter = held("meadow", NOW, 0.2)
		starter.eggs[1].quick = true
		expect(StationProgress.dueAt(starter, starter.eggs[1])).toBe(NOW + StationProgress.QUICK_SECONDS)
	end)

	it("keeps the warmth through the save, the client's copy and starting an egg", function()
		local p = held("safari", NOW - 60, 0.1, NOW - 5)
		local loaded = StationProgress.sanitize(p, NOW)
		expect(loaded.eggs[1].warm).toBe(0.1)
		expect(loaded.eggs[1].tended).toBe(NOW - 5)
		local sent = StationProgress.public(loaded)
		expect(sent.eggs[1].warm).toBe(0.1)
		expect(sent.eggs[1].tended).toBe(NOW - 5)
		-- a stored egg and a starter egg carry none; a save cannot hold more than the cap
		local stored = held("safari", nil, 0.1, NOW)
		local clean = StationProgress.sanitize(stored, NOW)
		expect(clean.eggs[1].warm).toBeNil()
		expect(clean.eggs[1].tended).toBeNil()
		local over = StationProgress.sanitize(held("safari", NOW - 60, 5, NOW), NOW)
		expect(over.eggs[1].warm).toBe(StationProgress.BROOD_CAP)
		local junk = held("safari", NOW - 60, "much" :: any, "never" :: any)
		local fixed = StationProgress.sanitize(junk, NOW)
		expect(fixed.eggs[1].warm).toBeNil()
		expect(fixed.eggs[1].tended).toBeNil()
		local waiting = held("safari", nil, nil)
		local started = StationProgress.start(waiting, 1, NOW)
		expect(started.eggs[1].warm).toBeNil()
	end)
end)
