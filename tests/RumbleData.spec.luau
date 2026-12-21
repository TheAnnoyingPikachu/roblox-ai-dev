--!strict
-- RumbleData is the leaf the Rumble data was split out of RumbleRules (STATION-355, decision 0199): what a screen, a
-- save check or the reward rules read, with no combat behind it. RumbleRules re-exports every name, so nothing that
-- read it there broke; these specs hold that, and that the leaf stays a leaf.
local fs = require("@lune/fs")
local T = require("./framework")
local RumbleData = require("../src/shared/RumbleData")
local RumbleRules = require("../src/shared/RumbleRules")
local StationConfig = require("../src/shared/StationConfig")
local StationRules = require("../src/shared/StationRules")

local describe, it, expect = T.describe, T.it, T.expect

-- Every name that moved: add one here when another does.
local MOVED = {
	"LEVELS",
	"NEEDS",
	"STAGES",
	"ITEMS",
	"TWISTS",
	"SUITS",
	"CHAIN",
	"DECK",
	"MOVE_DECK",
	"CARD_KINDS",
	"CHARGE",
	"FULL",
	"HAND_START",
	"OFFER",
	"PICKS",
	"DRUMS",
	"HUNTER",
	"AMBUSH",
	"BREAKER",
	"HIDE",
	"NIMBLE",
	"THORNS",
	"WIND",
	"LEECH",
	"TRAITS",
	"TRAIT_OF",
	"PRESS",
	"ODDS",
	"REFERENCE",
	"LEVEL_BONUS",
	"number",
	"headStart",
	"traitOf",
	"kindOf",
	"ofKind",
	"teamLevel",
	"odds",
	"unit",
}

-- What the combat keeps, even where it sits beside the data.
local STAYED = { "CHARGED_STAMINA", "SIZE", "sized", "WAVES", "KINDS", "INTRODUCES", "new", "snapshot", "aside" }

-- The modules the leaf may require (exactly these three), and the ones that must never be reachable from it.
local ALLOWED = { BattleRules = true, StationConfig = true, StationRules = true }
local FORBIDDEN =
	{ "RumbleRules", "RumbleCampaign", "StationProgress", "StationRewards", "StationGoals", "StationIntro" }

-- A source file without its comments (as Purity.spec reads them).
local function code(path: string): string
	local lines = {}
	for line in string.gmatch(fs.readFile(path) .. "\n", "(.-)\n") do
		table.insert(lines, (string.gsub(line, "%-%-.*$", "")))
	end
	return table.concat(lines, "\n")
end

-- The siblings a module requires by name, and how many times it names `require` at all (called or not).
local function requires(name: string): ({ string }, number)
	local body, found = code(`src/shared/{name}.luau`), {}
	for sibling in string.gmatch(body, 'require%("%./(%w+)"%)') do
		table.insert(found, sibling)
	end
	local _, calls = string.gsub(body, "%f[%w_]require%f[^%w_]", "")
	return found, calls
end

describe("RumbleData", function()
	it("is what RumbleRules still says, for every name that moved", function()
		local bad = {}
		for _, name in MOVED do
			local data, rules = (RumbleData :: any)[name], (RumbleRules :: any)[name]
			if data == nil or rules ~= data then
				table.insert(bad, name)
			end
		end
		expect(table.concat(bad, " ")).toBe("")
		expect(#MOVED).toBe(38)
	end)

	it("leaves the combat, and the data only it reads, in RumbleRules", function()
		local bad = {}
		for _, name in STAYED do
			if (RumbleData :: any)[name] ~= nil or (RumbleRules :: any)[name] == nil then
				table.insert(bad, name)
			end
		end
		expect(table.concat(bad, " ")).toBe("")
	end)

	it("keeps the card kinds in their order, and the tables RumbleRules.new reads", function()
		expect(table.concat(RumbleData.CARD_KINDS, " ")).toBe("a1 a2 a3 d1 d2 d3 u1 u2 u3 sweep double drain")
		local of = RumbleData.OF_KIND
		expect(`{of.a1.suit} {of.a1.stars} {of.u3.suit} {of.u3.stars}`).toBe("attack 1 utility 3")
		expect(`{of.double.suit} {of.double.stars} {of.double.move}`).toBe("move 1 double")
		expect(#RumbleData.TEST_DECK).toBe(15)
		expect(table.concat(RumbleData.TEST_DECK, " ", 1, 4)).toBe("a1 a1 a2 a3")
		expect(table.concat(RumbleData.TEST_DECK, " ", 13)).toBe("sweep double drain")
		local card = RumbleData.ofKind("double")
		expect(`{card and card.id} {card and card.suit} {card and card.move}`).toBe("0 move double")
		expect(RumbleData.ofKind("zz")).toBeNil()
		expect(RumbleData.kindOf({ id = 7, suit = "defense", stars = 2 })).toBe("d2")
	end)

	it("numbers a battle as it always did", function()
		expect(RumbleData.number(2, 3)).toBe(13)
		expect(RumbleData.number(1, 1)).toBe(1)
		expect(RumbleData.number(#RumbleData.STAGES, RumbleData.LEVELS)).toBe(100)
		expect(RumbleData.LEVELS).toBe(10)
	end)

	it("reads the leaf's LEVEL_BONUS in `unit`, the number a spec sets to see the stats alone", function()
		local a: StationRules.Owned = { s = "lion", stats = StationRules.versionStats("lion") :: StationConfig.Stats }
		local trained = {} :: any
		for _, stat in StationConfig.STATS do
			trained[stat] = 10
		end
		a.trained = trained
		local bonus = RumbleData.LEVEL_BONUS
		local with = RumbleData.unit(a)
		RumbleData.LEVEL_BONUS = 0
		local without = RumbleData.unit(a)
		RumbleData.LEVEL_BONUS = bonus
		expect(with.dmg > without.dmg).toBe(true)
		expect(with.dmg).toBe(RumbleRules.unit(a).dmg)
	end)

	-- A top-level require of a module that requires RumbleRules is a cycle, and lune hangs on a cycle (the run times out)
	-- before it reaches these asserts; the lazy form, inside a function, is what they catch.
	it("requires none of the combat, the campaign or the saves, in code or through what it requires", function()
		local direct, calls = requires("RumbleData")
		expect(calls).toBe(#direct) -- every `require` is a plain sibling one: none is lazy, aliased or built from a string
		local stray = {}
		for _, name in direct do
			if not ALLOWED[name] then
				table.insert(stray, name)
			end
		end
		expect(table.concat(stray, " ")).toBe("")

		-- the modules it reaches, however deep, and none of them is on the list
		local reached: { [string]: boolean } = {}
		local function reach(name: string)
			for _, sibling in (requires(name)) do
				if not reached[sibling] then
					reached[sibling] = true
					reach(sibling)
				end
			end
		end
		reach("RumbleData")
		local hit = {}
		for _, name in FORBIDDEN do
			if reached[name] then
				table.insert(hit, name)
			end
		end
		expect(table.concat(hit, " ")).toBe("")
		expect(reached.BattleRules).toBe(true) -- the walk found its way in
		expect(string.find(code("src/shared/RumbleData.luau"), "%f[%w_]RumbleRules%f[^%w_]")).toBeNil()
	end)

	-- RumbleRules holds copies of the moved names, taken when it loads: a write to one never reaches the leaf's own
	-- code (`unit` reads RumbleData.LEVEL_BONUS), so a spec sets the value on RumbleData.
	it("is never written through RumbleRules, in src or in the specs", function()
		local moved = {}
		for _, name in MOVED do
			moved[name] = true
		end
		local bad = {}
		local function scan(dir: string)
			for _, entry in fs.readDir(dir) do
				local path = `{dir}/{entry}`
				if fs.isDir(path) then
					scan(path)
				elseif string.sub(entry, -5) == ".luau" and path ~= "src/shared/RumbleRules.luau" then
					for field in string.gmatch(code(path), "%f[%w_]RumbleRules%.([%w_]+)%s*=[^=]") do
						if moved[field] then
							table.insert(bad, `{path}: {field}`)
						end
					end
				end
			end
		end
		scan("src")
		scan("tests")
		expect(table.concat(bad, ", ")).toBe("")
	end)

	-- STATION-356: these read only data, so they read it here and never load the 2,700-line combat (a combat name added
	-- to one of them is a new require of RumbleRules, which this fails; the two modules that also use combat are left out).
	it("is the only Rumble module the data-only readers load", function()
		local readers = {
			"src/shared/StationProgress.luau",
			"src/shared/StationGoals.luau",
			"src/shared/StationRewards.luau",
			"src/stations/Analytics.luau",
			"src/stations-client/Hud.client.luau",
			"src/stations-client/HudAnimals.luau",
			"src/stations-client/HudRanch.luau",
			"src/stations-client/HudIntro.luau",
			"src/stations-client/HudWaveMenu.luau",
			"tests/StationProgress.spec.luau",
		}
		local bad = {}
		for _, path in readers do
			if string.find(code(path), "RumbleRules", 1, true) then
				table.insert(bad, path)
			end
		end
		expect(table.concat(bad, ", ")).toBe("")
	end)
end)
