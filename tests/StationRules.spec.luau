--!strict
local T = require("./framework")
local Rng = require("../src/shared/Rng")
local LevelRules = require("../src/shared/LevelRules")
local StationConfig = require("../src/shared/StationConfig")
local StationRules = require("../src/shared/StationRules")
local StationProgress = require("../src/shared/StationProgress")
local StationRewards = require("../src/shared/StationRewards")

local describe, it, expect = T.describe, T.it, T.expect

local function owned(id: string, variant: string?): StationRules.Owned
	return { s = id, v = variant, stats = StationRules.versionStats(id, variant) :: StationConfig.Stats }
end

local function total(stats: StationConfig.Stats): number
	local n = 0
	for _, stat in StationConfig.STATS do
		n += (stats :: any)[stat]
	end
	return n
end

-- Seconds of training to take a stat from level 0 to level n.
local function secondsTo(n: number): number
	local seconds = 0
	for level = 1, n do
		seconds += StationRules.levelSeconds(level)
	end
	return seconds
end

describe("StationConfig", function()
	it("has egg odds that sum to 10000 and name real species, and rare drops that name real variants once", function()
		for _, egg in StationConfig.EGGS do
			local sum, rare = 0, 0
			for _, o in egg.odds do
				sum += o.bp
				expect(StationConfig.species(o.id) ~= nil).toBeTruthy()
			end
			local listed = {}
			for _, row in egg.rare do
				expect(StationConfig.variant(row.s, row.v) ~= nil).toBeTruthy()
				expect(listed[row.v]).toBeNil()
				listed[row.v] = true
				rare += row.ppm
				expect(row.ppm > 0 and row.ppm % 1 == 0).toBeTruthy()
			end
			if egg.only then -- variants only (decision 0110): no animals, and a variant every time
				expect(#egg.odds).toBe(0)
				expect(rare).toBe(if #egg.rare == 0 then 0 else StationRules.PPM) -- (the Crown Egg is empty for now)
			else
				expect(sum).toBe(10000)
				expect(rare < StationRules.PPM).toBeTruthy() -- its basic animals still hatch
			end
			expect(egg.coat == nil or StationConfig.coat(egg.coat) ~= nil).toBeTruthy()
		end
	end)

	it("covers every team role, with basic versions common to rare and stats in 1..100", function()
		local count = {}
		for _, sp in StationConfig.SPECIES do
			expect(table.find(StationConfig.GROUPS, sp.group) ~= nil).toBeTruthy()
			if sp.role ~= StationConfig.TITAN then
				expect(table.find(StationConfig.ROLES, sp.role) ~= nil).toBeTruthy()
				count[sp.role] = (count[sp.role] or 0) + 1
				expect(table.find(StationConfig.BASIC_RARITIES, sp.rarity) ~= nil).toBeTruthy()
				for _, stat in StationConfig.STATS do
					local x = (sp.stats :: any)[stat]
					expect(x >= 1 and x <= 100).toBeTruthy()
				end
			end
		end
		for _, role in StationConfig.ROLES do
			expect(count[role] >= 2).toBeTruthy()
		end
	end)

	it("has the small beta roster: a pack of cat, dog, meerkat, bird, giraffe and the Titan; three solitary", function()
		local group = {}
		for _, sp in StationConfig.SPECIES do
			group[sp.id] = sp.group
		end
		expect(#StationConfig.SPECIES).toBe(9)
		for _, id in { "lion", "jackal", "meerkat", "flamingo", "giraffe", "elephant" } do
			expect(group[id]).toBe("pack")
		end
		for _, id in { "cheetah", "rhino", "tortoise" } do
			expect(group[id]).toBe("solitary")
		end
	end)

	it(
		"has one Titan: epic by its power (decision 0110), with variants up to celestial, bigger than any basic animal",
		function()
			local biggest, titans = 0, 0
			for _, sp in StationConfig.SPECIES do
				if sp.role ~= StationConfig.TITAN then
					biggest = math.max(biggest, total(sp.stats))
				end
			end
			for _, sp in StationConfig.SPECIES do
				if sp.role == StationConfig.TITAN then
					titans += 1
					expect(sp.id).toBe("elephant")
					expect(sp.rarity).toBe("epic")
					local top = false
					for _, va in sp.variants do
						top = top or va.tier == "celestial"
					end
					expect(top).toBe(true)
					expect(total(sp.stats) > biggest).toBeTruthy()
				end
			end
			expect(titans).toBe(1)
		end
	)

	it(
		"opens twelve eggs up the waves, dearer each time: seven of animals, then five of variants only, of a rarity rising egg by egg",
		function()
			local rank = {}
			for k, r in StationConfig.RARITIES do
				rank[r] = k
			end
			expect(#StationConfig.EGGS).toBe(12)
			local wave, price, least = -1, 0, 0
			for k, egg in StationConfig.EGGS do
				expect(egg.xp > 0).toBeTruthy()
				if egg.gamble then -- the Golden Egg: open early and dear (decision 0137)
					expect(egg.id).toBe("golden")
				else
					expect((egg.wave or 0) >= wave).toBeTruthy()
					expect(egg.price > price).toBeTruthy()
					wave, price = egg.wave or 0, egg.price
				end
				expect(egg.only == (k >= 8) or (egg.only == nil and k < 8)).toBeTruthy()
				if k <= 2 then -- the Meadow Egg is open from the start, and the Wild Egg again (ECO-7; it was wave 5)
					expect(egg.wave).toBeNil()
				end
				if egg.wave and k > 2 and not egg.gamble then -- each later egg opens on a boss wave, before the wall (decision 0132)
					expect(egg.wave % LevelRules.BOSS_EVERY).toBe(0)
					expect(egg.wave < LevelRules.END_FROM + 20).toBeTruthy()
				end
				if egg.only then
					local low = math.huge
					for _, row in egg.rare do
						local va = StationConfig.variant(row.s, row.v) :: StationConfig.Variant
						low = math.min(low, rank[va.tier])
					end
					expect(low >= rank.epic).toBeTruthy()
					expect(low >= least).toBeTruthy()
					least = low
				end
			end
			expect(StationConfig.EGGS[12].wave).toBe(260) -- the Crown Egg: for the highest players
		end
	)

	it("gives every animal two egg variants, each epic or higher by its own power, named <word>_<species>", function()
		local rank = {}
		for k, r in StationConfig.RARITIES do
			rank[r] = k
		end
		local ids = {}
		for _, sp in StationConfig.SPECIES do
			expect(ids[sp.id]).toBeNil()
			ids[sp.id] = true
			local fromEggs = 0
			for _, va in sp.variants do
				fromEggs += if va.exclusive or StationConfig.secret(sp.id, va.id) then 0 else 1 -- (a secret egg's are extra)
			end
			expect(fromEggs >= 2 and fromEggs <= 4).toBe(true) -- and any exclusive ones besides (decisions 0117, 0136)
			if sp.role ~= StationConfig.TITAN then
				expect(table.find(StationConfig.BASIC_RARITIES, sp.rarity) ~= nil).toBeTruthy()
			end
			for _, va in sp.variants do
				expect(ids[va.id]).toBeNil()
				ids[va.id] = true
				expect(rank[va.tier] >= rank.epic).toBeTruthy()
				expect(va.mult > 1).toBeTruthy()
				expect(table.find(StationConfig.STATS, va.twist) ~= nil).toBeTruthy()
				expect(string.match(va.id, "^%l+_" .. sp.id .. "$") ~= nil).toBeTruthy() -- the model's name comes from it
			end
		end
	end)

	it(
		"gives every animal and variant the rarity its power earns, and leaves room for basic animals in the animal eggs",
		function()
			for _, sp in StationConfig.SPECIES do
				local titan = sp.role == StationConfig.TITAN
				local plain = StationRules.versionStats(sp.id, nil) :: StationConfig.Stats
				expect(StationRules.powerRarity(StationRules.total(plain), titan)).toBe(sp.rarity)
				for _, va in sp.variants do
					local st = StationRules.versionStats(sp.id, va.id) :: StationConfig.Stats
					expect(StationRules.powerRarity(StationRules.total(st), titan)).toBe(va.tier)
				end
			end
			for _, egg in StationConfig.EGGS do
				if not egg.only then
					local sum = 0
					for _, row in egg.rare do
						sum += row.ppm
					end
					expect(sum < StationRules.PPM).toBeTruthy() -- how often is SHANNON's, egg by egg (decision 0137)
				end
			end
		end
	)

	it("keeps a secret egg's animals out of every other egg and the families, and never sells it", function()
		expect(StationConfig.egg(StationConfig.DINO_EGG) == StationConfig.SECRET_EGGS[1]).toBe(true)
		for _, secret in StationConfig.SECRET_EGGS do
			expect(table.find(StationConfig.EGGS, secret)).toBeNil()
			local sum = 0
			for _, row in secret.rare do
				sum += row.ppm
				for _, egg in { StationConfig.STARTER_EGG, table.unpack(StationConfig.EGGS) } do
					for _, other in egg.rare do
						expect(`{egg.id} {other.v == row.v}`).toBe(`{egg.id} false`)
					end
				end
				expect(table.find(StationRewards.family(row.s), StationProgress.metKey(row.s, row.v))).toBeNil()
			end
			expect(sum).toBe(StationRules.PPM)
			local rich = StationProgress.defaults(0)
			rich.coins, rich.best = 1_000_000, 1000
			local ok, code = StationProgress.canBuy(rich, secret.id)
			expect(`{ok} {code}`).toBe("false egg")
		end
	end)

	it("gives every stat exactly one station and lets an egg hatch every species and every variant", function()
		for _, stat in StationConfig.STATS do
			local n = 0
			for _, st in StationConfig.STATIONS do
				n += if st.stat == stat then 1 else 0
			end
			expect(n).toBe(1)
		end
		for _, sp in StationConfig.SPECIES do
			local found = false
			for _, egg in StationConfig.EGGS do
				for _, o in egg.odds do
					found = found or o.id == sp.id
				end
			end
			expect(found).toBeTruthy()
			for _, va in sp.variants do
				local dropped = false
				for _, egg in StationConfig.EGGS do
					for _, row in egg.rare do
						dropped = dropped or (row.s == sp.id and row.v == va.id)
					end
				end
				-- an exclusive one never hatches (decision 0117); one in no egg is still to be decided (decision 0136)
				expect(dropped and va.exclusive == true).toBe(false)
			end
		end
	end)

	it("keeps the eternal rarity for the exclusive variants, the top of every rarity list", function()
		local n = 0
		for _, sp in StationConfig.SPECIES do
			for _, va in sp.variants do
				expect(va.exclusive == true).toBe(va.tier == "eternal")
				n += if va.exclusive then 1 else 0
			end
		end
		expect(n).toBe(4) -- the Sahara Guardian, Sahara Mammoth, Sunfire War-Tortoise and Molten Sun Rhino
		expect(StationConfig.RARITIES[#StationConfig.RARITIES]).toBe("eternal")
		for rarity, at in StationConfig.RARITY_FLOOR do
			expect(rarity == "eternal" or at < StationConfig.RARITY_FLOOR.eternal).toBeTruthy()
		end
	end)

	it("only finds a variant under its own species", function()
		expect(StationConfig.variant("cheetah", "lightning_cheetah") ~= nil).toBeTruthy()
		expect(StationConfig.variant("jackal", "lightning_cheetah")).toBeNil()
	end)
end)

describe("StationRules.versionStats", function()
	it("multiplies a variant's stats by its own mult and adds TWIST_PER x mult to its twist", function()
		local st = StationRules.versionStats("jackal", "pharaoh_jackal") :: StationConfig.Stats -- x5.75, +115 mana
		expect(st.speed).toBe(241)
		expect(st.mana).toBe(218)
		expect(st.defence).toBe(57)
	end)

	it("refuses unknown species and mismatched variants", function()
		expect(StationRules.versionStats("dragon", nil)).toBeNil()
		expect(StationRules.versionStats("jackal", "sun_lion")).toBeNil()
	end)

	it("makes every variant stronger than its basic version in every stat", function()
		for _, sp in StationConfig.SPECIES do
			local basic = owned(sp.id)
			for _, va in sp.variants do
				for _, stat in StationConfig.STATS do
					expect(StationRules.stat(owned(sp.id, va.id), stat) > StationRules.stat(basic, stat)).toBeTruthy()
				end
			end
		end
	end)
end)

describe("StationRules stat levels", function()
	it("levels a stat with time on its station, each level taking longer, and leaves the original alone", function()
		local c = owned("cheetah")
		expect(StationRules.level(c, "strength")).toBe(0)
		expect(StationRules.level(StationRules.train(c, "gym", secondsTo(1)), "strength")).toBe(1)
		expect(StationRules.level(StationRules.train(c, "gym", secondsTo(2) - 1), "strength")).toBe(1)
		local t = StationRules.train(c, "gym", secondsTo(7))
		expect(StationRules.level(t, "strength")).toBe(7)
		expect(StationRules.stat(t, "strength")).toBe(48) -- 35 x 6762 / 4900 = 48.3 (decision 0123)
		expect(StationRules.stat(t, "speed")).toBe(70)
		expect(StationRules.level(c, "strength")).toBe(0)
	end)

	it("makes every level take a little longer: 70 in under five days, then star levels of 27 to 36 hours", function()
		local hour, top = 3600, StationConfig.STAR_FROM
		expect(StationRules.levelSeconds(1)).toBe(120)
		for n = 2, StationConfig.MAX_LEVEL do
			local now, before = StationRules.levelSeconds(n), StationRules.levelSeconds(n - 1)
			expect(now > before).toBeTruthy()
			if n ~= top + 1 then -- the first star is the one jump: 12 hours to 27
				expect(now < before * 1.15).toBeTruthy()
			end
			expect(now == math.floor(now)).toBeTruthy() -- whole seconds
		end
		expect(StationRules.levelSeconds(60)).toBe(3 * hour)
		expect(StationRules.levelSeconds(top)).toBe(12 * hour)
		expect(StationRules.levelSeconds(top + 1)).toBe(27 * hour)
		expect(StationRules.levelSeconds(StationConfig.MAX_LEVEL)).toBe(36 * hour)
		-- one stat from 0 to 70 in about 4.6 days; all 70 stars about 91 days more
		local day = 24 * hour
		expect(secondsTo(top) > 4 * day and secondsTo(top) < 5 * day).toBeTruthy()
		local stars = secondsTo(StationConfig.MAX_LEVEL) - secondsTo(top)
		expect(stars > 85 * day and stars < 95 * day).toBeTruthy()
	end)

	it("makes a stat 3x at level 70, most of it by level 50, and 5.6x at 140 (decision 0123)", function()
		expect(StationRules.grown(0)).toBe(4900)
		expect(StationRules.grown(StationConfig.STAR_FROM)).toBe(3 * 4900)
		expect(StationRules.grown(50) > 2.8 * 4900).toBeTruthy()
		expect(StationRules.grown(StationConfig.MAX_LEVEL)).toBe(27440)
		for n = 1, StationConfig.MAX_LEVEL do
			expect(StationRules.grown(n) > StationRules.grown(n - 1)).toBeTruthy()
		end
		-- a star is worth less than an early level, more than the last few before 70
		local star = StationRules.grown(71) - StationRules.grown(70)
		expect(star < StationRules.grown(1) - StationRules.grown(0)).toBeTruthy()
	end)

	it("keeps part of a level between sessions", function()
		local c = owned("cheetah")
		local half = secondsTo(1) / 2
		local once = StationRules.train(c, "track", half)
		expect(StationRules.level(once, "speed")).toBe(0)
		expect(StationRules.level(StationRules.train(once, "track", half), "speed")).toBe(1)
	end)

	it("stops every stat at level 140 (70 stars), where the stat is 5.6x", function()
		local max = StationConfig.MAX_LEVEL
		for _, st in StationConfig.STATIONS do
			local c = owned("cheetah")
			local almost = StationRules.train(c, st.id, secondsTo(max) - 1)
			expect(StationRules.level(almost, st.stat)).toBe(max - 1)
			local done = StationRules.train(c, st.id, secondsTo(max))
			expect(StationRules.level(done, st.stat)).toBe(max)
			local more = StationRules.train(done, st.id, 1e9)
			expect(StationRules.level(more, st.stat)).toBe(max)
			expect(StationRules.stat(more, st.stat)).toBe((c.stats :: any)[st.stat] * 27440 // 4900)
		end
		expect(max).toBe(140)
	end)

	it("gives exact whole numbers where the maths is exact", function()
		-- 35 x 14700 / 4900 is exactly 105 and 35 x 27440 / 4900 exactly 196; floats could give one less
		local c = owned("cheetah")
		expect(StationRules.stat(StationRules.train(c, "gym", secondsTo(70)), "strength")).toBe(105)
		expect(StationRules.stat(StationRules.train(c, "gym", secondsTo(140)), "strength")).toBe(196)
	end)

	it("ignores an unknown station or no time", function()
		local c = owned("cheetah")
		expect(StationRules.train(c, "moon", 600)).toBe(c)
		expect(StationRules.train(c, "track", 0)).toBe(c)
		expect(StationRules.train(c, "track", -60)).toBe(c)
	end)
end)

describe("StationRules roles", function()
	it("takes the role from the species, whatever is trained", function()
		expect(StationRules.role(owned("lion"))).toBe("attack")
		expect(StationRules.role(owned("rhino"))).toBe("defense")
		expect(StationRules.role(owned("meerkat"))).toBe("utility")
		expect(StationRules.role(owned("elephant"))).toBe("titan")
		local trained = StationRules.train(owned("lion"), "library", 1e9)
		expect(StationRules.role(trained)).toBe("attack")
	end)
end)

describe("StationRules.hatch", function()
	it("picks species by cumulative basis points at the boundaries", function()
		local odds = (StationConfig.egg("meadow") :: StationConfig.Egg).odds
		expect(StationRules.pick(odds, 1)).toBe("flamingo")
		expect(StationRules.pick(odds, 3334)).toBe("flamingo")
		expect(StationRules.pick(odds, 3335)).toBe("jackal")
		expect(StationRules.pick(odds, 10000)).toBe("meerkat")
		expect(StationRules.pick({}, 1)).toBe("") -- a variant-only egg: its rare drops always hit first
	end)

	it("picks an egg's rare drops in the order it lists them, a basic animal past their total", function()
		local rare = (StationConfig.egg("safari") :: StationConfig.Egg).rare -- six epic variants, 3,571 in a million each
		local function drop(r: number): string?
			local row = StationRules.pickRare(rare, r)
			return row and row.v
		end
		expect(drop(1)).toBe("amber_giraffe")
		expect(drop(3571)).toBe("amber_giraffe")
		expect(drop(3572)).toBe("earth_rhino")
		expect(drop(21426)).toBe("storm_meerkat")
		expect(drop(21427)).toBeNil()
		expect(drop(1_000_000)).toBeNil()
	end)

	it("hatches a variant only from an egg that lists it, as its own animal", function()
		local rng = Rng.seed(7)
		local listed = {}
		for _, row in (StationConfig.egg("safari") :: StationConfig.Egg).rare do
			listed[row.v] = true
		end
		local shadow = 0
		for _ = 1, 60000 do -- the Safari Egg lists the King Flamingo at 1 in 280: about 214 here
			local a
			a, rng = StationRules.hatch("safari", rng)
			local animal = a :: StationRules.Owned
			if animal.v then
				expect(listed[animal.v]).toBe(true) -- never the Sun Lion or the Pharaoh Jackal: not in this egg
			end
			shadow += if animal.v == "peacock_flamingo" then 1 else 0
		end
		expect(shadow >= 150 and shadow <= 290).toBeTruthy()
	end)

	it("refuses an unknown egg without using the rng", function()
		local a, rng = StationRules.hatch("nope", 123)
		expect(a).toBeNil()
		expect(rng).toBe(123)
	end)

	it("is reproducible from the same seed", function()
		local a1 = StationRules.hatch("safari", Rng.seed(7)) :: StationRules.Owned
		local a2 = StationRules.hatch("safari", Rng.seed(7)) :: StationRules.Owned
		expect(a1.s).toBe(a2.s)
		expect(a1.v).toBe(a2.v)
		expect(a1.stats.speed).toBe(a2.stats.speed)
		for _, stat in StationConfig.STATS do
			expect(StationRules.level(a1, stat)).toBe(StationRules.level(a2, stat))
		end
	end)

	it("rolls a base level from 1 to 15, each higher number less likely than the one before", function()
		expect(StationConfig.BASE_MAX).toBe(15)
		expect(StationRules.BASE_ROLL).toBe(630)
		expect(StationRules.baseLevel(1)).toBe(1)
		expect(StationRules.baseLevel(77)).toBe(1)
		expect(StationRules.baseLevel(78)).toBe(2)
		expect(StationRules.baseLevel(623)).toBe(14)
		expect(StationRules.baseLevel(624)).toBe(15)
		expect(StationRules.baseLevel(630)).toBe(15)
		local share = table.create(15, 0)
		for r = 1, StationRules.BASE_ROLL do
			share[StationRules.baseLevel(r)] += 1
		end
		for level = 2, 15 do
			expect(share[level - 1] - share[level]).toBe(StationConfig.BASE_STEP) -- the same step down each time
		end
		expect(share[15] * 90).toBe(StationRules.BASE_ROLL) -- a 15 is exactly 1 in 90
	end)

	it("hatches mostly basics and rare variants, with the version's stats and base levels of 1 to 15", function()
		local rng = Rng.seed(42)
		local seen, variants = {}, 0
		local tally = table.create(StationConfig.BASE_MAX, 0)
		local N = 20000
		for _ = 1, N do
			local a
			a, rng = StationRules.hatch("meadow", rng)
			local animal = a :: StationRules.Owned
			seen[animal.s] = true
			if animal.v then
				variants += 1
				expect(StationConfig.variant(animal.s, animal.v) ~= nil).toBeTruthy()
			end
			local base = StationRules.versionStats(animal.s, animal.v) :: StationConfig.Stats
			local maxed = 0
			for _, stat in StationConfig.STATS do
				expect((animal.stats :: any)[stat]).toBe((base :: any)[stat])
				local level = StationRules.level(animal, stat)
				if level == StationConfig.STAR_FROM then
					maxed += 1 -- the jackpot (about 1 in 100,000 hatches)
				else
					expect(level >= 1 and level <= StationConfig.BASE_MAX).toBeTruthy()
					tally[level] += 1
				end
			end
			expect(maxed <= 1).toBeTruthy()
		end
		for _, o in (StationConfig.egg("meadow") :: StationConfig.Egg).odds do
			expect(seen[o.id]).toBe(true)
		end
		expect(variants).toBe(0) -- the Meadow Egg holds only the commons (decision 0137)
		-- 120,000 base levels: low numbers are common, a 15 is rare but happens
		expect(tally[1] > tally[5] and tally[5] > tally[10] and tally[10] > tally[15]).toBeTruthy()
		expect(tally[15] > 0).toBeTruthy()
	end)

	it(
		"rolls a coat after the animal (decision 0110): about 1 hatch in 59, its egg's signature coat 5 times as often",
		function()
			local meadow = StationConfig.egg("meadow") :: StationConfig.Egg
			expect(StationRules.pickCoat(meadow, 100)).toBe("prismatic")
			expect(StationRules.pickCoat(meadow, 101)).toBe("spectral")
			expect(StationRules.pickCoat(meadow, 17000)).toBe("verdant")
			expect(StationRules.pickCoat(meadow, 17001)).toBeNil()
			local rng = Rng.seed(11)
			local coats, rainbows, same = 0, 0, true
			for _ = 1, 20000 do
				local a
				a, rng = StationRules.hatch("meadow", rng)
				local animal = a :: StationRules.Owned
				local plain = StationRules.versionStats(animal.s, animal.v) :: StationConfig.Stats
				for _, stat in StationConfig.STATS do
					same = same and (animal.stats :: any)[stat] == (plain :: any)[stat] -- the buff is in `stat`, not stored
				end
				same = same and (animal.rainbow == true) == (animal.coat == "rainbow") -- never false: nothing extra in a save
				coats += if animal.coat then 1 else 0
				rainbows += if animal.coat == "rainbow" then 1 else 0
			end
			expect(coats >= 250 and coats <= 430).toBeTruthy() -- 340 expected
			expect(rainbows >= 20 and rainbows <= 65).toBeTruthy() -- 1 in 500 (it was 1 in 200): 40 expected
			expect(same).toBe(true)
			local tally = {}
			for _ = 1, 20000 do -- the Wild Egg's signature coat is Storm
				local a
				a, rng = StationRules.hatch("wild", rng)
				local id = (a :: StationRules.Owned).coat
				if id then
					tally[id] = (tally[id] or 0) + 1
				end
			end
			expect((tally.storm or 0) > 3 * (tally.ember or 0)).toBeTruthy()
			local prismatic = 0
			expect((StationRules.hatch("crown", rng))).toBeNil() -- empty for now (decision 0137)
			local crown = StationConfig.egg("crown") :: StationConfig.Egg
			for _ = 1, 2000 do -- the Crown Egg: always a coat, Prismatic about 1 in 9
				local roll
				roll, rng = Rng.int(rng, 1, StationRules.PPM)
				local coat = StationRules.pickCoat(crown, roll)
				expect(coat ~= nil).toBeTruthy()
				prismatic += if coat == "prismatic" then 1 else 0
			end
			expect(prismatic >= 150 and prismatic <= 280).toBeTruthy()
		end
	)

	it("buffs one stat by 12% for a stat coat, every stat by 30% for Prismatic", function()
		local stats = { speed = 100, strength = 100, stamina = 100, mana = 100, health = 100, defence = 100 }
		for _, stat in StationConfig.STATS do
			expect(StationRules.stat({ s = "lion", stats = stats, coat = "ember" }, stat)).toBe(
				if stat == "strength" then 112 else 100
			)
			expect(StationRules.stat({ s = "lion", stats = stats, coat = "prismatic" }, stat)).toBe(130)
			expect(StationRules.stat({ s = "lion", stats = stats, coat = "gilded" }, stat)).toBe(100)
		end
	end)

	it("gives a rainbow animal 5% more of every stat, rounded up, at any level", function()
		expect((StationConfig.coat("rainbow") :: StationConfig.Coat).all).toBe(5)
		local function lion(level: number, rainbow: boolean?): StationRules.Owned
			local trained = {} :: any
			for _, stat in StationConfig.STATS do
				trained[stat] = level
			end
			return {
				s = "lion",
				stats = StationRules.versionStats("lion", nil) :: StationConfig.Stats,
				trained = trained,
				rainbow = rainbow,
			}
		end
		for _, level in { 0, 1, 35, StationConfig.MAX_LEVEL } do
			for _, stat in StationConfig.STATS do
				local plain = StationRules.stat(lion(level), stat)
				local coated = StationRules.stat(lion(level, true), stat)
				expect(coated).toBe(plain + math.ceil(plain * 5 / 100))
				expect(coated > plain).toBeTruthy() -- every stat gains at least 1
			end
		end
		-- exact where 5% is a whole number, one up where it is not
		local stats = { speed = 100, strength = 8, stamina = 20, mana = 21, health = 1, defence = 399 }
		local want = { speed = 105, strength = 9, stamina = 21, mana = 23, health = 2, defence = 419 }
		for _, stat in StationConfig.STATS do
			expect(StationRules.stat({ s = "lion", stats = stats, rainbow = true }, stat)).toBe((want :: any)[stat])
			expect(StationRules.stat({ s = "lion", stats = stats }, stat)).toBe((stats :: any)[stat])
		end
	end)

	it("has a tiny jackpot that hatches exactly one stat at level 70", function()
		expect(StationConfig.JACKPOT_PPM * 10000).toBe(StationRules.PPM) -- 1 in 10,000
		-- force the jackpot on, then off, to check both paths; put the real chance back after
		local real = StationConfig.JACKPOT_PPM
		local good = true
		local rng = Rng.seed(5)
		for _, forced in { StationRules.PPM, 0 } do
			StationConfig.JACKPOT_PPM = forced
			for _ = 1, 500 do
				local a
				a, rng = StationRules.hatch("wild", rng)
				local maxed = 0
				for _, stat in StationConfig.STATS do
					local level = StationRules.level(a :: StationRules.Owned, stat)
					if level == StationConfig.STAR_FROM then
						maxed += 1
					elseif level < 1 or level > StationConfig.BASE_MAX then
						good = false
					end
				end
				good = good and maxed == (if forced == 0 then 0 else 1)
			end
		end
		StationConfig.JACKPOT_PPM = real
		expect(good).toBe(true)
	end)

	it("drops a Titan from the Golden Egg about 1 time in 600: the gamble", function()
		local rng = Rng.seed(9)
		local titans, special = 0, 0
		for _ = 1, 40000 do
			local a
			a, rng = StationRules.hatch("golden", rng)
			local animal = a :: StationRules.Owned
			if StationRules.role(animal) == StationConfig.TITAN then
				titans += 1
				special += if animal.v then 1 else 0
			end
		end
		expect(titans >= 30 and titans <= 110).toBeTruthy() -- the Elephant is one of seven epics sharing 1 in 100: about 60
		expect(special <= 12).toBeTruthy() -- its variants: a few in a million each
	end)

	it("reports the variant tier as the rarity, else the species rarity", function()
		expect(StationRules.rarity(owned("lion"))).toBe("rare")
		expect(StationRules.rarity(owned("cheetah", "lightning_cheetah"))).toBe("epic")
		expect(StationRules.rarity(owned("elephant"))).toBe("epic")
		expect(StationRules.rarity(owned("lion", "sun_lion"))).toBe("divine")
	end)
end)

describe("StationConfig foes (the Hexbound)", function()
	it(
		"are knights, archers, mages, ogres and dragons with real roles, groups and stats, and are not animals",
		function()
			local ids = {}
			for _, sp in StationConfig.SPECIES do
				ids[sp.id] = true
				for _, va in sp.variants do
					ids[va.id] = true
				end
			end
			for _, f in StationConfig.FOES do
				expect(ids[f.id]).toBeNil()
				ids[f.id] = true
				expect(table.find(StationConfig.FOE_KINDS, f.kind) ~= nil).toBeTruthy()
				expect(table.find(StationConfig.ROLES, f.role) ~= nil).toBeTruthy()
				expect(table.find(StationConfig.GROUPS, f.group) ~= nil).toBeTruthy()
				for _, stat in StationConfig.STATS do
					local x = (f.stats :: any)[stat]
					expect(x >= StationConfig.STAT_MIN and x <= StationConfig.STAT_MAX).toBeTruthy()
				end
				expect(StationConfig.species(f.id)).toBeNil()
				-- its line on the card under the cursor (STATION-166): short enough for the card's two lines
				expect(f.about ~= nil and #(f.about :: string) >= 20 and #(f.about :: string) <= 100).toBeTruthy()
				expect(StationConfig.foe(f.id)).toBe(f)
				expect(StationRules.role({ s = f.id, stats = f.stats })).toBe(f.role)
				if f.kind == "dragon" then
					expect(f.from).toBeNil()
					expect(f.boss ~= nil and f.boss % LevelRules.BOSS_EVERY == 0).toBeTruthy()
				else
					expect(f.boss).toBeNil()
					expect(f.from ~= nil).toBeTruthy()
				end
			end
		end
	)

	it("open with all three roles from wave 1 and a dragon for the first boss wave", function()
		local roles, first = {}, math.huge
		for _, f in StationConfig.FOES do
			if f.from == 1 then
				roles[f.role] = true
			end
			if f.boss then
				first = math.min(first, f.boss)
			end
		end
		for _, role in StationConfig.ROLES do
			expect(roles[role]).toBe(true)
		end
		expect(first).toBe(LevelRules.BOSS_EVERY)
		expect(StationConfig.foe("dragon")).toBeNil()
		expect(StationConfig.foe("elephant")).toBeNil() -- an animal is not a foe either
	end)
end)

describe("Save stores (decision 0160)", function()
	it("set 1 keeps the first names; a later set adds its number, so raising it starts every save fresh", function()
		local was = StationConfig.SAVE_SET
		StationConfig.SAVE_SET = 1
		expect(StationConfig.store("StationsProfile")).toBe("StationsProfile")
		StationConfig.SAVE_SET = 2
		expect(StationConfig.store("StationsProfile")).toBe("StationsProfile2")
		expect(StationConfig.store("StationsBestWave")).toBe("StationsBestWave2")
		StationConfig.SAVE_SET = was
		expect(was >= 2).toBe(true) -- SHANNON's wipe of 2026-12-04
	end)
end)
