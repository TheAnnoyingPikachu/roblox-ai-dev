--!strict
-- The reasons to come back (decision 0178): family rewards, badges, reward codes, the Breach open to everyone and
-- the time an alert is due.
local T = require("./framework")
local Codes = require("../src/stations/Codes")
local BreachRules = require("../src/shared/BreachRules")
local StationConfig = require("../src/shared/StationConfig")
local StationProgress = require("../src/shared/StationProgress")
local StationRewards = require("../src/shared/StationRewards")
local StationRules = require("../src/shared/StationRules")

local describe, it, expect = T.describe, T.it, T.expect

local NOW = 1800000000

local function fresh(): StationProgress.Profile
	return StationProgress.defaults(NOW)
end

-- Put animal `s` (variant `v`) on `p`, every stat at `level`.
local function add(p: StationProgress.Profile, s: string, v: string?, level: number?): StationProgress.Animal
	local trained = {} :: any
	for _, stat in StationConfig.STATS do
		trained[stat] = level or 0
	end
	local a: StationProgress.Animal = {
		id = p.nextId,
		s = s,
		v = v,
		stats = StationRules.versionStats(s, v) :: StationConfig.Stats,
		trained = trained,
	}
	p.nextId += 1
	table.insert(p.animals, a)
	return a
end

local function inside(items: StationRewards.Items): { StationRules.Owned }
	local out = {}
	for _ in items.eggs do
		table.insert(out, { s = "jackal", stats = StationRules.versionStats("jackal", nil) :: StationConfig.Stats })
	end
	return out
end

local function claim(p: StationProgress.Profile, s: string): (boolean, string?)
	local items = StationRewards.resolve(p, StationRewards.FAMILY)
	local _, ok, why = StationRewards.claimFamily(p, s, items, inside(items), NOW)
	return ok, why
end

local function fillFamily(p: StationProgress.Profile, s: string)
	for _, key in StationRewards.family(s) do
		local v = string.match(key, "/(.*)$") :: string
		add(p, s, if v == "" then nil else v)
	end
end

describe("Family rewards (decision 0178)", function()
	it("counts the plain animal and the variants an egg can give, so every family can be finished", function()
		expect(table.concat(StationRewards.family("tortoise"), " ")).toBe(
			"tortoise/ tortoise/island_tortoise tortoise/woodland_tortoise tortoise/mesa_tortoise"
		)
		expect(#StationRewards.family("nothing")).toBe(0)
		local drops: { [string]: boolean } = {}
		for _, egg in StationConfig.EGGS do
			for _, o in egg.odds do
				drops[StationProgress.metKey(o.id, nil)] = true
			end
			for _, r in egg.rare do
				drops[StationProgress.metKey(r.s, r.v)] = true
			end
		end
		for _, sp in StationConfig.SPECIES do
			for _, key in StationRewards.family(sp.id) do
				expect(`{key} {drops[key]}`).toBe(`{key} true`)
			end
		end
	end)

	it("pays once, only while every animal of it is owned", function()
		local p = fresh()
		fillFamily(p, "tortoise")
		local last = table.remove(p.animals) :: StationProgress.Animal
		p.met = { StationProgress.metKey(last.s, last.v) } -- seen is not owned
		local ok, why = claim(p, "tortoise")
		expect(`{ok} {why}`).toBe("false family")
		table.insert(p.animals, last)
		expect((claim(p, "tortoise"))).toBe(true)
		expect(p.samples).toBe(StationRewards.FAMILY.samples)
		expect(#p.eggs).toBe(2)
		local again, code = claim(p, "tortoise")
		expect(`{again} {code}`).toBe("false claimed")
		table.remove(p.animals) -- released and hatched again: still claimed
		table.insert(p.animals, last)
		expect((claim(p, "tortoise"))).toBe(false)
		expect((claim(p, "nothing"))).toBe(false)
	end)
end)

describe("Reward codes (decision 0178)", function()
	local function redeem(p: StationProgress.Profile, key: string): (boolean, string?)
		local items = StationRewards.resolve(p, { samples = 1 })
		local _, ok, why = StationRewards.redeem(p, key, items, {}, NOW)
		return ok, why
	end

	it("reads a code whatever its case and the spaces round it, and nothing too long or odd", function()
		expect(StationRewards.codeKey("  welcome \n")).toBe("WELCOME")
		expect(StationRewards.codeKey("")).toBeNil()
		expect(StationRewards.codeKey("two words")).toBeNil()
		expect(StationRewards.codeKey(string.rep("a", StationProgress.CODE_LENGTH + 1))).toBeNil()
		for key in Codes.LIST do
			expect(StationRewards.codeKey(key)).toBe(key)
		end
	end)

	it("redeems each code once a save, and no more than a save can remember", function()
		local p = fresh()
		expect((redeem(p, "WELCOME"))).toBe(true)
		local ok, why = redeem(p, "WELCOME")
		expect(`{ok} {why} {p.samples}`).toBe("false code_used 1")
		while #p.codes < StationProgress.MAX_CODES do
			table.insert(p.codes, `OLD{#p.codes}`)
		end
		local full, code = redeem(p, "NEW")
		expect(`{full} {code}`).toBe("false code_limit")
	end)

	it("takes a live code from the config inside its caps", function()
		expect(Codes.find("WELCOME", nil)).toBe(Codes.LIST.WELCOME)
		expect(Codes.find("SUMMER", nil)).toBeNil()
		local live = { summer = { pays = 1e9, samples = "x", egg = "golden" }, empty = {}, junk = 5 }
		local gift = Codes.find("SUMMER", live) :: Codes.Gift
		expect(`{gift.pays} {gift.samples} {gift.egg}`).toBe(`{Codes.MAX_PAYS} 0 nil`)
		local eggs = Codes.find("E", { e = { egg = "best", eggs = 99 } }) :: Codes.Gift
		expect(`{eggs.egg} {eggs.eggs}`).toBe(`best {Codes.MAX_EGGS}`)
		expect(Codes.find("EMPTY", live)).toBeNil()
		expect(Codes.find("JUNK", live)).toBeNil()
	end)

	it("keeps claims and codes through a save, drops junk, and never sends the codes to the client", function()
		local p = fresh()
		p.families, p.codes = { "lion" }, { "WELCOME" }
		local back = StationProgress.sanitize(p, NOW)
		expect(`{back.families[1]} {back.codes[1]}`).toBe("lion WELCOME")
		local junk = StationProgress.sanitize({ families = { "lion", "lion", "no", 3 }, codes = { "A", "A", 4 } }, NOW)
		expect(`{#junk.families} {#junk.codes}`).toBe("1 1")
		expect(StationProgress.public(back).codes).toBeNil()
		expect(back.codes[1]).toBe("WELCOME")
	end)
end)

describe("Badges (decision 0178)", function()
	local function earned(p: StationProgress.Profile): string
		return table.concat(StationRewards.badges(p), " ")
	end

	it("says what a save has earned: a hatch, a Titan, each region's boss", function()
		local p = fresh()
		expect(earned(p)).toBe("")
		add(p, "meerkat")
		expect(earned(p)).toBe("hatch")
		add(p, "elephant")
		p.best = 19
		expect(earned(p)).toBe("hatch titan region1")
		p.best = 20
		expect(earned(p)).toBe("hatch titan region1 region2")
	end)

	it("has a place for every badge's id, and no other", function()
		local p = fresh()
		add(p, "elephant")
		p.best = 1e6
		local all = StationRewards.badges(p)
		for _, name in all do
			expect(StationConfig.BADGES[name] ~= nil).toBe(true)
		end
		local n = 0
		for _ in StationConfig.BADGES do
			n += 1
		end
		expect(#all).toBe(n)
	end)
end)

describe("The Breach, open to everyone (decision 0178)", function()
	it("takes the Titan in the slot, else the strongest animal, one not training first", function()
		local p = fresh()
		expect(BreachRules.entrant(p)).toBeNil()
		local weak = add(p, "meerkat")
		local strong = add(p, "lion", nil, 30)
		expect((BreachRules.entrant(p) :: any).id).toBe(strong.id)
		strong.at = "gym"
		expect((BreachRules.entrant(p) :: any).id).toBe(weak.id)
		weak.at = "track"
		expect((BreachRules.entrant(p) :: any).id).toBe(strong.id)
		local titan = add(p, "elephant")
		p.titan = titan.id
		expect((BreachRules.entrant(p) :: any).id).toBe(titan.id)
		expect(#p.team).toBe(0) -- the save is not touched
	end)

	it("gives the animal the War Camp, as in a wave", function()
		local p = fresh()
		add(p, "meerkat")
		p.upgrades.armory = 1
		local a = BreachRules.entrant(p) :: any
		expect(a.camp.attack).toBe(StationProgress.value(p, "armory"))
	end)

	it("lets one young animal alone win, and counts it as a helper beside Titans", function()
		local young: StationRules.Owned =
			{ s = "meerkat", stats = StationRules.versionStats("meerkat", nil) :: StationConfig.Stats }
		local function play(team: { StationRules.Owned }): BreachRules.Fight
			local fight = BreachRules.start(team)
			for k = 1, BreachRules.LEAVES * 2 do
				BreachRules.advance(fight, k / 2)
				for i in fight.titans do
					BreachRules.strike(fight, i, 1)
				end
			end
			return fight
		end
		expect(play({ young }).over).toBe("won")
		local titan: StationRules.Owned = {
			s = "elephant",
			stats = StationRules.versionStats("elephant", nil) :: StationConfig.Stats,
			trained = { strength = 140, speed = 140, health = 140, defence = 140, mana = 140, stamina = 140 } :: any,
		}
		local fight = play({ young, titan, titan, titan, titan, titan, titan, titan, titan })
		local r = BreachRules.results(fight)
		expect(r.dealt[1] < fight.maxHp * BreachRules.HELPER_PCT / 100).toBe(true)
		expect(r.helped[1]).toBe(true)
	end)
end)

describe("When an alert is due (decision 0178)", function()
	it("waits for the last egg still hatching, and says nothing when nothing is waiting", function()
		local p = fresh()
		expect(StationProgress.readyAt(p, NOW)).toBeNil()
		add(p, "meerkat")
		expect(StationProgress.readyAt(p, NOW)).toBeNil()
		local inner = { s = "jackal", stats = StationRules.versionStats("jackal", nil) :: StationConfig.Stats }
		p.eggs = {
			{ egg = "meadow", animal = inner, since = NOW - 10 * 86400 }, -- ready already: they know
			{ egg = "meadow", animal = inner }, -- stored
		}
		expect(StationProgress.readyAt(p, NOW)).toBeNil()
		table.insert(p.eggs, { egg = "safari", animal = inner, since = NOW })
		table.insert(p.eggs, { egg = "wild", animal = inner, since = NOW })
		local late = StationProgress.dueAt(p, p.eggs[3]) :: number
		expect(late > NOW + StationProgress.READY_MIN).toBe(true)
		expect(StationProgress.readyAt(p, NOW)).toBe(late)
	end)

	it("else waits for a training animal's next level, and never calls back sooner than READY_MIN", function()
		local p = fresh()
		local a = add(p, "meerkat")
		a.at, a.since = "gym", NOW
		expect(StationProgress.readyAt(p, NOW)).toBe(NOW + StationProgress.READY_MIN)
		local b = add(p, "lion", nil, 60)
		b.at, b.since = "track", NOW
		a.trained = b.trained
		local seconds = StationRules.levelSeconds(61) * 100 / StationProgress.value(p, "grounds")
		expect(StationProgress.readyAt(p, NOW)).toBe(math.floor(NOW + seconds))
	end)
end)
