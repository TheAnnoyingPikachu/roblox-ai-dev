--!strict
local T = require("./framework")
local FishingRules = require("../src/shared/FishingRules")
local Rng = require("../src/shared/Rng")
local StationConfig = require("../src/shared/StationConfig")
local StationProgress = require("../src/shared/StationProgress")
local StationRewards = require("../src/shared/StationRewards")
local StationRules = require("../src/shared/StationRules")

local describe, it, expect = T.describe, T.it, T.expect

local NOW = 1794787200
local R = FishingRules.REFILL

local function at(level: number): StationProgress.Profile
	local p = StationProgress.defaults(0)
	p.upgrades.fishing = level
	return p
end

describe("FishingRules bait (decision 0159)", function()
	it("gives a new save a full bucket, one more bait for every level", function()
		for level = 0, 5 do
			local p = at(level)
			expect(FishingRules.bait(p, NOW)).toBe(3 + level)
			expect(FishingRules.nextBait(p, NOW)).toBeNil()
		end
	end)

	it("takes one bait a cast and brings one back every REFILL, never past the bucket", function()
		local p = at(0)
		for k = 1, 3 do
			local _, ok = FishingRules.cast(p, NOW)
			expect(ok).toBeTruthy()
			expect(FishingRules.bait(p, NOW)).toBe(3 - k)
		end
		local _, ok, code = FishingRules.cast(p, NOW)
		expect(ok).toBe(false)
		expect(code).toBe("no_bait")
		expect(FishingRules.nextBait(p, NOW)).toBe(R) -- the first cast from a full bucket started the clock
		expect(FishingRules.bait(p, NOW + R - 1)).toBe(0)
		expect(FishingRules.bait(p, NOW + R)).toBe(1)
		-- a cast part way to the next bait keeps the time already waited
		FishingRules.cast(p, NOW + R + 200)
		expect(FishingRules.bait(p, NOW + R + 200)).toBe(0)
		expect(FishingRules.nextBait(p, NOW + R + 200)).toBe(R - 200)
		expect(FishingRules.bait(p, NOW + 100 * R)).toBe(3)
	end)

	it("keeps a stored clock behind the server's, and reads a missing one as a full bucket", function()
		expect(StationProgress.sanitize({ fish = NOW + 5000 }, NOW).fish).toBe(NOW)
		local p = StationProgress.sanitize({ upgrades = { fishing = 2 } }, NOW)
		expect(FishingRules.bait(p, NOW)).toBe(5)
	end)

	it("refuses a cast with no room for an egg, since the catch may be one", function()
		local p = at(0)
		for _ = 1, StationProgress.value(p, "hatchery") + StationProgress.value(p, "cellar") do
			table.insert(p.eggs, { egg = "meadow", animal = { s = "jackal" } :: any })
		end
		for _ = 1, StationProgress.MAX_PENDING do
			table.insert(p.rewards.pending, { egg = "meadow", animal = { s = "jackal" } :: any })
		end
		local _, ok, code = FishingRules.cast(p, NOW)
		expect(ok).toBe(false)
		expect(code).toBe("eggs_full")
	end)
end)

describe("FishingRules catches and the reel", function()
	it("lists catches whose chances add up to a million, eggs that exist, and nothing but eggs and items", function()
		local sum = 0
		for _, c in FishingRules.CATCHES do
			sum += c.ppm
			expect(c.tier >= 1 and c.tier <= 5).toBeTruthy()
			expect(c.prize.rainbow == nil and c.prize.jackpot == nil and c.prize.animal == nil).toBeTruthy()
			expect(c.prize.egg ~= "best").toBeTruthy() -- the Lost Egg is the one below the best (QA sweep, ECO-4)
			if c.prize.egg and c.prize.egg ~= "below" then
				expect(StationConfig.egg(c.prize.egg)).toBeTruthy()
			end
		end
		expect(sum).toBe(1000000)
		local p = at(0)
		p.best = 100
		expect(table.concat(FishingRules.items(p, 7).eggs, " ")).toBe("divine") -- the Lost Egg with the Celestial Egg open
	end)

	it("catches the secret Ocean Egg, which hatches the Lionfish Lion or the Orca Elephant (0197)", function()
		local ocean
		for k, c in FishingRules.CATCHES do
			if c.id == "ocean" then
				ocean = k
			end
		end
		expect(ocean).toBeTruthy()
		expect(table.concat(FishingRules.items(at(0), ocean :: number).eggs, " ")).toBe(StationConfig.OCEAN_EGG)
		local rng = Rng.seed(11)
		local seen = {}
		for _ = 1, 100 do
			local a
			a, rng = StationRules.hatch(StationConfig.OCEAN_EGG, rng)
			local got = `{(a :: StationRules.Owned).s} {(a :: StationRules.Owned).v}`
			expect(
				got == "jackal ocean_jackal"
					or got == "lion ocean_lion"
					or got == "rhino ocean_rhino"
					or got == "elephant ocean_elephant"
			).toBe(true)
			seen[got] = true
		end
		-- 30 / 27.5 / 27.5 / 15: all four turn up in 100
		expect(
			seen["jackal ocean_jackal"]
				and seen["lion ocean_lion"]
				and seen["rhino ocean_rhino"]
				and seen["elephant ocean_elephant"]
		).toBe(true)
	end)

	it("makes the harder catches likelier with more power, and every roll lands on one", function()
		local low, high = FishingRules.odds(100), FishingRules.odds(250)
		local total = 0
		for k, c in FishingRules.CATCHES do
			total += high[k]
			expect(math.abs(low[k] - c.ppm / 1e6) < 1e-9).toBeTruthy()
			if c.tier >= 3 then
				expect(high[k] > low[k]).toBeTruthy()
			end
		end
		expect(math.abs(total - 1) < 1e-9).toBeTruthy()
		expect(FishingRules.roll(100, 0)).toBe(1)
		expect(FishingRules.roll(100, 0.999999)).toBe(#FishingRules.CATCHES)
		expect(FishingRules.roll(250, 1)).toBe(#FishingRules.CATCHES)
	end)

	it("pays coins in whole wave pays' worth", function()
		local p = at(0)
		p.best = 7
		local items = FishingRules.items(p, 1)
		expect(items.coins).toBe(math.floor(0.5 * StationRewards.wavePay(p)))
		p.best = 100
		expect(FishingRules.items(p, 1).coins).toBe(1274) -- half of 2,549 (it was 4,229)
		expect(#FishingRules.items(p, 2).eggs).toBe(1)
	end)

	it("widens the zone with power and fights harder by tier, never landing faster than minReel", function()
		local u = StationConfig.upgrade("fishing") :: StationConfig.Upgrade
		local last = FishingRules.reel(u.base, 1)
		for _, l in u.levels do
			local r = FishingRules.reel(l.value, 1)
			expect(r.zone > last.zone).toBeTruthy()
			expect(r.zone <= 0.35).toBeTruthy()
			last = r
		end
		for tier = 2, 5 do
			expect(FishingRules.reel(100, tier).speed > FishingRules.reel(100, tier - 1).speed).toBeTruthy()
			expect(FishingRules.minReel(tier) > FishingRules.minReel(tier - 1)).toBeTruthy()
		end
		expect(FishingRules.minReel(1)).toBe((1 - FishingRules.START) * FishingRules.reel(250, 1).fill)
	end)

	it("adds one bait for every Fishing Hole level", function()
		local u = StationConfig.upgrade("fishing") :: StationConfig.Upgrade
		for level, l in u.levels do
			expect(FishingRules.bucket(l.value)).toBe(FishingRules.bucket(u.base) + level)
		end
	end)
end)

describe("FishingRules fight (decision 0189)", function()
	local function coin(): number
		return 0.5
	end
	-- a player who sees at once: winds in while it rests, holding against it, and lets go while it runs
	local function play(tier: number, power: number): (string?, number)
		local reel = FishingRules.reel(power, tier)
		local f = FishingRules.hook(reel, coin)
		local t, dt = 0, 1 / 60
		while t < FishingRules.MAX_REEL do
			local how = FishingRules.fight(f, reel, dt, not f.run and f.tension < 0.6, -f.dir, coin)
			t += dt
			if how then
				return how, t
			end
		end
		return nil, t
	end

	it("lands every tier for a player with no lost moment, never sooner than minReel", function()
		for tier = 1, 5 do
			for _, power in { 100, 250 } do
				local how, took = play(tier, power)
				expect(how).toBe("landed")
				expect(took >= FishingRules.minReel(tier) - 1e-6).toBeTruthy()
			end
		end
	end)

	it("snaps a line reeled through a run, and loses a catch that is never reeled", function()
		local reel = FishingRules.reel(100, 5)
		local held, let = FishingRules.hook(reel, coin), FishingRules.hook(reel, coin)
		local snapped, away = nil, nil
		for _ = 1, 3600 do
			snapped = snapped or FishingRules.fight(held, reel, 1 / 60, true, 0, coin)
			away = away or FishingRules.fight(let, reel, 1 / 60, false, 0, coin)
		end
		expect(snapped).toBe("snapped")
		expect(away).toBe("away")
	end)

	it("strains a stronger line less", function()
		local weak, strong = FishingRules.reel(100, 3), FishingRules.reel(250, 3)
		local a, b = FishingRules.hook(weak, coin), FishingRules.hook(strong, coin)
		a.run, b.run = true, true
		FishingRules.fight(a, weak, 0.1, true, 0, coin)
		FishingRules.fight(b, strong, 0.1, true, 0, coin)
		expect(b.tension < a.tension).toBeTruthy()
	end)
end)
