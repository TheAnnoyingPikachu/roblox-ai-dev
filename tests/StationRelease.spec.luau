--!strict
-- The release checks (QA sweep, REL-19; decision 0168, batch 8). Two kinds:
--   * The release switches are pinned to what they are today. Opening one (a wipe, trading, a Robux product, the
--     campaign, the production store) then means changing its line here in the same pull request, on purpose.
--   * The server's requests. StationsServer is a server script and cannot run under Lune, so its request table is
--     read as text: every request has a handler and an `args` list made of kit Payload validators only (the kit
--     refuses any argument past that list), and nothing but the kit's Request and Rumble Turns' Press listens to a
--     client.
--     shortcut: this reads the source as stylua lays it out, it drives no handler, a fake `game` to load the script
--     under Lune (or a test place) is what a test of each handler needs.
local T = require("./framework")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local StationConfig = require("../src/shared/StationConfig")
local StationProgress = require("../src/shared/StationProgress")
local StationTrade = require("../src/shared/StationTrade")

local describe, it, expect = T.describe, T.it, T.expect

local SERVER = "src/stations/StationsServer.server.luau"

describe("Release switches (change one only on purpose, with its line here)", function()
	it("keeps the save set: raising SAVE_SET starts every player from nothing (decision 0160)", function()
		expect(StationConfig.SAVE_SET).toBe(2)
		expect(StationConfig.store("StationsProfile")).toBe("StationsProfile2")
	end)

	it("gives the public universe unsuffixed stores, every one of them (decision 0181)", function()
		expect(StationConfig.PRODUCTION_UNIVERSE).toBe(10778849796)
		local source = fs.readFile(SERVER)
		expect(string.find(source, 'name = StationConfig.store("StationsProfile")', 1, true) ~= nil).toBe(true)
		expect(string.find(source, "productionUniverseId = StationConfig.PRODUCTION_UNIVERSE", 1, true) ~= nil).toBe(
			true
		)
		for _, name in { "BestBoard", "Notify", "TowerBoard", "TradeLedger" } do
			local other = fs.readFile(`src/stations/{name}.luau`)
			expect(`{name} {string.find(other, "Saves.suffix()", 1, true)}`).toBe(`{name} nil`)
		end
	end)

	it("ships no asset id still waiting for its upload", function()
		for _, folder in { "src/stations-client", "src/stations", "src/shared" } do
			for _, name in fs.readDir(folder) do
				local path = `{folder}/{name}`
				if fs.isFile(path) then
					local waiting = string.match(fs.readFile(path), "rbxassetid://@%w+@")
					expect(`{path} {waiting}`).toBe(`{path} nil`)
				end
			end
		end
	end)

	it("keeps trading off", function()
		expect(StationTrade.ON).toBe(false)
	end)

	it("sells nothing for Robux: no product has an id", function()
		expect(#StationConfig.PRODUCTS).toBe(4)
		for _, item in StationConfig.PRODUCTS do
			expect(`{item.id} {item.product}`).toBe(`{item.id} nil`)
		end
	end)

	it("has Rumble Turns' campaign and its intro open to everyone", function()
		expect(StationConfig.RUMBLE_OPEN).toBe(true)
	end)

	it("keeps the Wheel Duel campaign for the admin until P15 flips it (decision 0199)", function()
		expect(StationConfig.WHEEL_OPEN).toBe(false)
	end)

	it("keeps the Fossil Dig under construction (decision 0180)", function()
		expect(StationConfig.DIG_OPEN).toBe(false)
	end)

	it("keeps the beta's reward, and gives none once BETA_GIFT is nil", function()
		local gift = StationConfig.BETA_GIFT
		expect(`{gift and gift.s} {gift and gift.v}`).toBe("lion sahara_lion")
		StationConfig.BETA_GIFT = nil
		local p = StationProgress.defaults(0)
		local _, ok, why, animal = StationProgress.betaGift(p, nil)
		StationConfig.BETA_GIFT = gift
		expect(`{ok} {why} {animal}`).toBe("false done nil")
		expect(p.beta).toBe(false)
	end)
end)

-- QA sweep, REL-20: the place mapped the whole of src/shared, so every phone downloaded the other games' rules.
-- stations.project.json now lists this game's modules one by one: a require of one that is not listed there breaks
-- the built place, which this catches.
describe("What the place ships", function()
	it("holds every shared module this game requires and no other", function()
		local need: { [string]: boolean } = {}
		local function read(path: string, shared: boolean)
			for line in string.gmatch(fs.readFile(path), "[^\n]+") do
				local code = (string.gsub(line, "%-%-.*", ""))
				local patterns = { 'WaitForChild%("(%w+)"%)', "Shared%.(%w+)" }
				if shared then
					table.insert(patterns, 'require%("%./(%w+)"%)') -- a sibling
				end
				for _, pattern in patterns do
					for name in string.gmatch(code, pattern) do
						if not need[name] and fs.isFile(`src/shared/{name}.luau`) then
							need[name] = true
							read(`src/shared/{name}.luau`, true)
						end
					end
				end
			end
		end
		local function walk(dir: string)
			for _, name in fs.readDir(dir) do
				local path = `{dir}/{name}`
				if fs.isDir(path) then
					walk(path)
				elseif string.sub(name, -5) == ".luau" then
					read(path, false)
				end
			end
		end
		for _, dir in { "src/stations", "src/stations-client", "src/kit", "src/kit-roblox" } do
			walk(dir)
		end
		read("src/relay/Props.luau", false)

		local shipped = serde.decode("json", fs.readFile("stations.project.json")).tree.ReplicatedStorage.Shared
		expect(shipped["$path"]).toBeNil()
		local listed, needed = {}, {}
		for name, node in shipped do
			if name ~= "$className" then
				expect(node["$path"]).toBe(`src/shared/{name}.luau`)
				table.insert(listed, name)
			end
		end
		for name in need do
			table.insert(needed, name)
		end
		table.sort(listed)
		table.sort(needed)
		expect(table.concat(listed, " ")).toBe(table.concat(needed, " "))
	end)
end)

-- The text from the `{` at `open` to its matching `}`, both left out.
local function braces(text: string, open: number): string
	local depth = 0
	for i = open, #text do
		local c = string.sub(text, i, i)
		if c == "{" then
			depth += 1
		elseif c == "}" then
			depth -= 1
			if depth == 0 then
				return string.sub(text, open + 1, i - 1)
			end
		end
	end
	error("unbalanced braces")
end

describe("The server's requests, read from its source", function()
	local source = fs.readFile(SERVER)
	local from = string.find(source, "\n\tactions = {\n", 1, true) :: number
	local actions = braces(source, from + #"\n\tactions = ")

	-- every request: its name and its own text, up to the next one
	local list: { { name: string, text: string } } = {}
	local at = 1
	while true do
		local s, e, name = string.find(actions, "\n\t\t([%w_]+) = {", at)
		if s == nil then
			break
		end
		table.insert(list, { name = name :: string, text = "{" .. braces(actions, e :: number) .. "}" })
		at = (e :: number) + 1
	end

	it("finds the request table", function()
		expect(#list >= 60).toBe(true)
		local names = {}
		for _, a in list do
			names[a.name] = true
		end
		for _, name in { "buy", "trade_ask", "rumble_turn", "rumble_campaign", "intro", "upgrade", "wave" } do
			expect(`{name} {names[name]}`).toBe(`{name} true`)
		end
	end)

	it("gives every request a handler and an args list of kit Payload validators and nothing else", function()
		for _, a in list do
			local open = select(2, string.find(a.text, "args = {", 1, true))
			expect(`{a.name} args {open ~= nil}`).toBe(`{a.name} args true`)
			-- what is left of the list once every `Payload.<kind>(...)` is taken out: nothing but commas
			local rest = string.gsub(braces(a.text, open :: number), "Payload%.%a+%b()", "")
			expect(`{a.name} [{(string.gsub(rest, "[%s,]", ""))}]`).toBe(`{a.name} []`)
			local handler = string.match(a.text, "handler = ([%w_%.]+)")
			expect(`{a.name} handler {handler ~= nil}`).toBe(`{a.name} handler true`)
		end
	end)

	it("lets a client reach the server only through the kit's Request and Rumble Turns' Press", function()
		local listeners = {}
		for _, dir in { "src/stations", "src/kit-roblox/modules" } do
			for _, name in fs.readDir(dir) do
				if string.sub(name, -5) == ".luau" then
					local text = fs.readFile(`{dir}/{name}`)
					local _, events = string.gsub(text, "%.OnServerEvent", "")
					local _, invokes = string.gsub(text, "%.OnServerInvoke", "")
					if events + invokes > 0 then
						table.insert(listeners, `{name} {events} {invokes}`)
					end
				end
			end
		end
		table.sort(listeners)
		expect(table.concat(listeners, ", ")).toBe("Remotes.luau 0 1, StationsServer.server.luau 1 0")
	end)
end)

describe("Rift Dive with the Wheel open (decision 0199, P12b)", function()
	-- shortcut: the wave fight is a server script Lune cannot run, so this reads the sources as stylua lays them out
	-- (a comment could satisfy a find); a fake `game` to drive waveFight is what a test of the pay itself needs.
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end

	it("pays no wave clear that raises the best, and sets no stars, once StationConfig.WHEEL_OPEN is true", function()
		local source = fs.readFile(SERVER)
		local clears = 0
		for call in string.gmatch(source, "StationProgress%.clear%([^\n]*") do
			clears += 1
			-- (the flag is the fifth argument, after the friend)
			expect(string.match(call, "%.friend, StationConfig%.WHEEL_OPEN%)%)$") ~= nil).toBe(true)
		end
		expect(clears).toBe(2) -- (waveFight's: a fight the taps won and one the sim won untouched)
		local stars = string.find(source, "StationProgress.setStars(", 1, true)
		expect(stars ~= nil).toBe(true)
		expect(string.find(source, "StationProgress.setStars(", (stars :: number) + 1, true)).toBeNil()
		local before = string.sub(source, math.max(1, (stars :: number) - 120), stars :: number)
		expect(has(before, "if not StationConfig.WHEEL_OPEN then")).toBe(true)
	end)

	it(
		"shows the pay a dive will make, no first clear, no stars, and a retry no higher than the campaign opened",
		function()
			local source = fs.readFile(SERVER)
			expect(has(source, "if StationConfig.WHEEL_OPEN then StationProgress.replayed(copy, level) else copy,")).toBe(
				true
			)
			expect(has(source, "first = level > copy.best and not StationConfig.WHEEL_OPEN,")).toBe(true)
			expect(has(source, "out.stars, out.dive = 0, true")).toBe(true)
			expect(has(source, "out.retry = math.min(level, (if saved then saved.best else 0) + 1)")).toBe(true)
			local menu = fs.readFile("src/stations-client/HudWaveMenu.luau")
			expect(
				has(menu, "if StationConfig.WHEEL_OPEN then StationProgress.replayed(S.profile, S.wave) else S.profile")
			).toBe(true)
			expect(has(menu, "StationProgress.payout(shown, S.wave,")).toBe(true)
			local hud = fs.readFile("src/stations-client/Hud.client.luau")
			expect(has(hud, "S.wave = payload.retry or payload.wave")).toBe(true)
			expect(has(hud, "S.wave = math.min(S.wave, payload.retry)")).toBe(true)
		end
	)
end)
