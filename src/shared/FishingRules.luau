--!strict
-- Pure Animal Stations rules for the Fishing Hole (decision 0159). A cast takes one bait from the bucket; what is on
-- the line (eggs and items, never fish: SHANNON) is rolled by the server at the cast; a bite comes after a wait and is
-- hooked and fought on the client (`hook` and `fight`, decision 0189), then landed with `fish_land`. The Fishing Hole's
-- upgrade gives fishing power (percent, `StationProgress.value(p, "fishing")`): a bigger bucket, a stronger line and
-- luckier catches. Bait comes back on the save's `fish` clock. No Roblox APIs: the server passes the clock and the
-- rolls, the client its own random numbers.
-- Draft numbers, none playtested.

local StationConfig = require("./StationConfig")
local StationProgress = require("./StationProgress")
local StationRewards = require("./StationRewards")

local FishingRules = {}

type Profile = StationProgress.Profile

FishingRules.REFILL = 600 -- seconds for one bait to come back
FishingRules.BITE_MIN, FishingRules.BITE_MAX = 2, 6 -- seconds from the cast to the bite
FishingRules.HOOK = 1 -- seconds a bite waits to be hooked (judged on the client)
FishingRules.START = 0.4 -- how far in a catch is when it is hooked (1 lands it, 0 loses it)
FishingRules.MAX_REEL = 60 -- a catch not landed this long after its bite has got away

-- What can be on the line: its reward (StationRewards.Spec, coins in wave pays), how hard it fights on the reel
-- (`tier`, 1 to 5) and its chance in a million at fishing power 100 (`odds`: power makes the harder ones likelier).
export type Catch = { id: string, name: string, tier: number, ppm: number, prize: StationRewards.Spec }
FishingRules.CATCHES = {
	{ id = "pouch", name = "Coin Pouch", tier = 1, ppm = 390000, prize = { pays = 0.5 } },
	{ id = "meadow", name = "Meadow Egg", tier = 1, ppm = 150000, prize = { egg = "meadow" } },
	{ id = "jar", name = "Sample Jar", tier = 2, ppm = 150000, prize = { samples = 2 } },
	{ id = "train", name = "Training Charm", tier = 2, ppm = 100000, prize = { boost = "train", seconds = 600 } },
	{ id = "hatch", name = "Hatching Charm", tier = 2, ppm = 100000, prize = { boost = "hatch", seconds = 600 } },
	{ id = "chest", name = "Coin Chest", tier = 3, ppm = 60000, prize = { pays = 3 } },
	{ id = "lost", name = "Lost Egg", tier = 4, ppm = 30000, prize = { egg = "below" } }, -- (QA sweep, ECO-4: was the best egg)
	{ id = "treasure", name = "Sunken Treasure", tier = 4, ppm = 9000, prize = { pays = 8, samples = 8 } },
	{ id = "ocean", name = "Ocean Egg", tier = 4, ppm = 10000, prize = { egg = StationConfig.OCEAN_EGG } }, -- (decision 0196)
	{ id = "golden", name = "Golden Egg", tier = 5, ppm = 1000, prize = { egg = "golden" } },
} :: { Catch }

-- Fishing power: 100 at a new ranch, its level's value after (StationConfig.UPGRADES "fishing").
function FishingRules.power(p: Profile): number
	return StationProgress.value(p, "fishing")
end

-- How many bait the bucket holds: 3, and one more for every 30 power over 100.
function FishingRules.bucket(power: number): number
	return 3 + math.floor((power - 100) / 30)
end

-- The bait in `p`'s bucket at `now`: one for every REFILL since the clock, up to the bucket. A new save's is full.
function FishingRules.bait(p: Profile, now: number): number
	return math.clamp(math.floor((now - p.fish) / FishingRules.REFILL), 0, FishingRules.bucket(FishingRules.power(p)))
end

-- Seconds until the next bait comes back, or nil while the bucket is full.
function FishingRules.nextBait(p: Profile, now: number): number?
	if FishingRules.bait(p, now) >= FishingRules.bucket(FishingRules.power(p)) then
		return nil
	end
	return FishingRules.REFILL - (now - p.fish) % FishingRules.REFILL
end

-- Each catch's chance (0 to 1, adding up to 1) at `power`: a catch is luck ^ ((tier - 1) / 2) times likelier.
function FishingRules.odds(power: number): { number }
	local luck, weights, sum = power / 100, {}, 0
	for k, c in FishingRules.CATCHES do
		weights[k] = c.ppm * luck ^ ((c.tier - 1) / 2)
		sum += weights[k]
	end
	for k, w in weights do
		weights[k] = w / sum
	end
	return weights
end

-- Which catch a roll (0 to 1) lands on at `power`.
function FishingRules.roll(power: number, r: number): number
	local odds = FishingRules.odds(power)
	for k, chance in odds do
		r -= chance
		if r < 0 then
			return k
		end
	end
	return #odds
end

-- How a catch of `tier` fights at `power`: `zone`, how much the line can take (a new ranch's is `ZONE`); `speed`, how
-- hard and how long it runs; `turn`, how often it changes the side it pulls to; `fill`, the seconds of good reeling
-- that bring it in from nothing; `lose`, the seconds a run takes to get it all back.
export type Reel = { zone: number, speed: number, turn: number, fill: number, lose: number }
function FishingRules.reel(power: number, tier: number): Reel
	local up = math.clamp((power - 100) / 150, 0, 1)
	return {
		zone = 0.26 + 0.09 * up,
		speed = 0.35 + 0.15 * (tier - 1),
		turn = 1.4 - 0.15 * (tier - 1),
		fill = 2.5 + 0.5 * tier,
		lose = 6 + 3 * up,
	}
end

-- The least time from a bite to a landing: reeled from START with no moment lost.
function FishingRules.minReel(tier: number): number
	return (1 - FishingRules.START) * FishingRules.reel(100, tier).fill
end

local ZONE = 0.26 -- FishingRules.reel's zone at power 100

-- A hooked catch: how far in it is, how strained the line is, whether it is running (for `swap` more seconds) and
-- which side it pulls to (`dir`, -1 left or 1 right, for `turn` more seconds).
export type Fight = { progress: number, tension: number, run: boolean, swap: number, dir: number, turn: number }

local function within(rng: () -> number, a: number, b: number): number
	return a + (b - a) * rng()
end

function FishingRules.hook(reel: Reel, rng: () -> number): Fight
	local dir = if rng() < 0.5 then -1 else 1
	return { progress = FishingRules.START, tension = 0.2, run = false, swap = 1.2, dir = dir, turn = reel.turn * 2 }
end

-- One step of the fight: `reeling` is the player winding in, `lean` (-1 to 1) the side the rod is held to. Reeling a
-- resting catch brings it in, best with the rod held against its pull and never faster than `minReel` allows; reeling
-- a running one strains the line; letting go eases the line and gives some back. "landed", "snapped" or "away" once
-- it is over.
function FishingRules.fight(
	f: Fight,
	reel: Reel,
	dt: number,
	reeling: boolean,
	lean: number,
	rng: () -> number
): string?
	f.swap -= dt
	f.turn -= dt
	if f.swap <= 0 then
		f.run = not f.run
		f.swap = if f.run
			then within(rng, 0.6, 1) * (0.6 + reel.speed)
			else within(rng, 1.7, 2.7) / (0.75 + 0.6 * reel.speed)
	end
	if f.turn <= 0 then
		f.dir = -f.dir
		f.turn = within(rng, 1.4, 2.4) * reel.turn
	end
	local strain = (ZONE / reel.zone) ^ 2 -- the Fishing Hole's upgrade is what makes the line stronger
	local against = math.clamp(-lean * f.dir, -1, 1)
	if reeling then
		if f.run then
			f.tension += dt * (0.2 + 2.5 * reel.speed) * strain
		else
			f.progress += dt / reel.fill * (if against > 0.3 then 1 else 0.5)
			f.tension += dt * (0.22 - 0.34 * against) * strain
		end
	else
		f.tension -= dt * 0.55
		f.progress -= dt / reel.lose * (if f.run then 0.55 else 0.2)
	end
	f.tension = math.clamp(f.tension, 0, 1)
	if f.tension >= 1 then
		return "snapped"
	elseif f.progress >= 1 then
		return "landed"
	elseif f.progress <= 0 then
		return "away"
	end
	return nil
end

-- What catch `k` gives `p` now: coins in whole wave pays' worth, rounded down.
function FishingRules.items(p: Profile, k: number): StationRewards.Items
	local items = StationRewards.resolve(p, FishingRules.CATCHES[k].prize)
	items.coins = math.floor(items.coins)
	return items
end

-- Cast at `now`: one bait from the bucket. Refused with no bait, or with no room for an egg (a catch may be one).
function FishingRules.cast(p: Profile, now: number): (Profile, boolean, string?)
	local bait, bucket = FishingRules.bait(p, now), FishingRules.bucket(FishingRules.power(p))
	if bait <= 0 then
		return p, false, "no_bait"
	elseif not StationRewards.canGrant(p, StationRewards.resolve(p, { egg = "meadow" })) then
		return p, false, "eggs_full"
	end
	-- a full bucket starts refilling now; otherwise the next bait keeps the time it has already waited
	p.fish = if bait >= bucket then now - (bucket - 1) * FishingRules.REFILL else p.fish + FishingRules.REFILL
	return p, true, nil
end

return FishingRules
