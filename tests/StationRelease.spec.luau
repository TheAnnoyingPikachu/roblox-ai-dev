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

	it("keeps the preview map and scenery out of the public game (decision 0203)", function()
		for _, file in { "SelectMap.luau", "SavannahLife.client.luau", "CanyonPreview.client.luau" } do
			local source = fs.readFile("src/stations-preview/" .. file)
			expect(string.find(source, "PRODUCTION_UNIVERSE", 1, true) ~= nil).toBe(true)
		end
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

-- A source file's code: its comments are left out, so a line of one cannot stand in for the code it names.
local function codeOf(path: string): string
	return (string.gsub(fs.readFile(path), "%-%-[^\n]*", ""))
end

-- The text of the top-level function that starts at `marker` in `source`: up to the `end` at the left edge.
local function functionAt(source: string, marker: string): string
	local from = string.find(source, marker, 1, true)
	assert(from, `{marker} is not in the source`)
	local to = string.find(source, "\nend\n", from :: number, true)
	assert(to, `{marker} has no end`)
	return string.sub(source, from :: number, to :: number)
end

describe("The Wheel's bounty and tower (decision 0199, P12c)", function()
	-- shortcut: Rumble and the server script need a Roblox place Lune does not have, so these read their code as
	-- stylua lays it out, line by line where a line is a guard; the pure parts (WheelMode, WheelRun.sheet, the judge's
	-- options) have behavioural specs of their own. A fake `game` to drive Rumble is what would replace them.
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end

	local function before(source: string, first: string, second: string): boolean
		local a, b = string.find(source, first, 1, true), string.find(source, second, 1, true)
		return a ~= nil and b ~= nil and a < b
	end

	it(
		"takes the two requests from the admin only until StationConfig.WHEEL_OPEN, with the campaign's own gates",
		function()
			local source = codeOf(SERVER)
			local gate = functionAt(source, "local function wheelAside(")
			expect(before(gate, "not (StationConfig.WHEEL_OPEN or isAdmin(player))", "saves.get(player)")).toBe(true)
			for _, text in
				{
					'if not (StationConfig.WHEEL_OPEN or isAdmin(player)) then\n\t\treturn false, "admin"',
					'elseif partyOf[player] then\n\t\treturn false, "in_run"',
					'if at ~= nil and at ~= "map" then',
					'\t\treturn false, "tutorial"',
					'elseif tower and not RumbleCampaign.towerOpen(copy) then\n\t\treturn false, "tower"',
					'elseif not tower and RumbleCampaign.claimed(copy, day) then\n\t\treturn false, "claimed"',
					'Rumble.wheelBusy(player)\n\t\tor (b and b.campaign and not RumbleRules.aside(b) and b.phase ~= "lost" and b.phase ~= "cleared")\n\tthen\n\t\treturn false, "in_battle"',
					"if tower then RumbleCampaign.tower(copy) else RumbleCampaign.bounty(copy, day)",
					"if not ok then\n\t\treturn false, why",
				}
			do
				expect(has(gate, text)).toBe(true)
			end
			-- (a refused start leaves what is on as it was: nothing is backed out of before the last of the gates)
			expect(before(gate, "RumbleCampaign.canStart(copy, aside.stage", "rumbleOut(player)")).toBe(true)
			expect(has(source, "wheel_bounty = {\n\t\t\targs = {},")).toBe(true)
			expect(has(source, "wheel_tower = {\n\t\t\targs = {},")).toBe(true)
			expect(has(source, "return wheelAside(player, false)")).toBe(true)
			expect(has(source, "return wheelAside(player, true)")).toBe(true)
		end
	)

	it("pays a bounty with claim and a floor with climbed, only on a win, never the campaign's bank", function()
		local step = functionAt(codeOf(SERVER), "local function wheelStep(")
		local aside = string.sub(step, 1, string.find(step, "elseif not won then", 1, true) :: number)
		for _, text in
			{
				'local won = info.out.kind == "next" or info.out.kind == "cleared"',
				'if info.kind == "bounty" then\n\t\tif not won or info.bounty == nil then\n\t\t\treturn nil\n\t\tend',
				"local stage, bounty, state, first = info.stage, info.bounty, rng, true",
				"RumbleCampaign.claim(q, stage, bounty, state, friend)",
				'elseif info.kind == "tower" then',
				"local week = RumbleCampaign.week(StationRewards.day(os.time()))",
				"local paid = info.paid or { coins = 0 }",
				"\t\tif won then\n\t\t\tlocal floor, coins, first = RumbleData.number(info.stage, info.level), 0, true",
				"RumbleCampaign.climbed(q, floor, week, friend)",
				"paid.coins += coins",
				"if StationConfig.WHEEL_OPEN and saves.isOnline(player) then",
			}
		do
			expect(has(aside, text)).toBe(true)
		end
		for _, never in { "WheelPay", "StationProgress.clear", "RumbleCampaign.bank", "RumbleCampaign.settle" } do
			expect(has(aside, never)).toBe(false)
		end
		-- (a loss logs what the card campaign's loss does, P11c, and pays nothing: the whole branch is pinned, so nothing
		-- can be added between the event and the return; a comment taken out leaves a space at a line's end)
		local flat = (string.gsub(step, "[ \t]+\n", "\n"))
		expect(
			has(
				flat,
				'elseif not won then\n\t\tAnalytics.event(player, "RumbleLost", 1, `region {info.stage}`, `level {info.level}`)\n\t\treturn nil\n\tend\n\tlocal day, state, first = StationRewards.day(os.time()), rng, true'
			)
		).toBe(true)
		expect(has(step, "WheelPay.step(q, info.stage, info.level, info.out, day, friend, state)")).toBe(true)
	end)

	it("reads and writes the kept campaign run for the campaign alone, and finishes each fight by its kind", function()
		local rumble = codeOf("src/stations/Rumble.luau")
		local remember = functionAt(rumble, "local function remember(")
		expect(has(remember, 'if c.kind ~= "campaign" then\n\t\treturn\n\telseif run then\n\t\tkept[')).toBe(true)
		-- (the slot is written by `remember` and by `Rumble.wheelCampaign`, which only a campaign reaches: its stale sweep, its fresh start and its keep)
		local campaign = functionAt(rumble, "function Rumble.wheelCampaign(")
		local campaignAt = string.find(rumble, "function Rumble.wheelCampaign(", 1, true) or 0
		local rememberAt = string.find(rumble, "local function remember(", 1, true) or 0
		local writes = 0
		for at in string.gmatch(rumble, "()kept%[[^%]]*%]%s*=[^=]") do
			writes += 1
			local pos: number = at :: any
			local inRemember = pos > rememberAt and pos < rememberAt + #remember
			local inCampaign = pos > campaignAt and pos < campaignAt + #campaign
			expect(inRemember or inCampaign).toBe(true)
		end
		expect(writes).toBe(5) -- (remember's two; the stale sweep, the fresh start and the keep)
		expect(has(functionAt(rumble, "function Rumble.wheelOut("), "remember(player, c, nil, 0)")).toBe(true)
		local nextLevel = functionAt(rumble, "function Rumble.wheelNext(")
		expect(has(nextLevel, "WheelMode.nextRun(c.kind, c.stage, #W.owned, c.out, now)")).toBe(true)
		expect(has(nextLevel, "remember(player, c, run, now)")).toBe(true)
		local input = functionAt(rumble, "function Rumble.wheelInput(")
		expect(has(input, "WheelMode.outcome(c.kind, c.run, verdict")).toBe(true)
		expect(has(input, "remember(player, c, upNext, now)")).toBe(true)
		expect(has(input, "kind = c.kind, bounty = c.bounty, paid = c.paid")).toBe(true)
		local busy = functionAt(rumble, "function Rumble.wheelBusy(")
		expect(has(busy, 'return c ~= nil and c.kind == "campaign" and c.out == nil')).toBe(true)
		expect(
			has(
				functionAt(rumble, "local function runOf("),
				'floor = if c.kind == "tower" then WheelMode.floor(run) else nil'
			)
		).toBe(true)
		local mode = functionAt(rumble, "function Rumble.wheelMode(")
		expect(has(mode, "run = WheelMode.towerRun(p, #team, os.time())")).toBe(true)
		expect(has(mode, "lv, bounty, run = WheelMode.bountyLevel(p, day, team, titan)")).toBe(true)
		expect(has(mode, "paid = { coins = 0 }")).toBe(true)
	end)

	it("makes the judge and the client's mirror from the same options, and sends the sheet with the redraws", function()
		local rumble = codeOf("src/stations/Rumble.luau")
		local _, sheets = string.gsub(rumble, "WheelRun%.sheet%(lv%)", "")
		expect(sheets).toBe(4) -- (a campaign level, its next level, a bounty or a climb, the lesson)
		expect(
			has(
				codeOf("src/stations-client/WheelRound.luau"),
				"W.new(show.fighters, seed, WheelShow.options(show.fight, show))"
			)
		).toBe(true)
		expect(has(codeOf("src/shared/WheelJudge.luau"), "W.new(fighters, seed, WheelShow.options(fight, opts))")).toBe(
			true
		)
	end)
end)

describe("The Wheel's bounty and tower on the client (decision 0199, P12d)", function()
	-- shortcut: the HUD scripts need a Roblox place Lune does not have, so these read their code as stylua lays it out;
	-- the wording's one pure piece (WheelMode.about) has a behavioural spec of its own. A fake `game` to drive the HUD is
	-- what would replace them.
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end
	local function count(source: string, text: string): number
		local n, at = 0, 1
		while true do
			local from, to = string.find(source, text, at, true)
			if from == nil then
				return n
			end
			n, at = n + 1, (to :: number) + 1
		end
	end

	it(
		"points the War Map's two cards at the Wheel's requests when it is open, and at the card combat's until then",
		function()
			local menu = codeOf("src/stations-client/HudWaveMenu.luau")
			for _, text in
				{
					'send(if StationConfig.WHEEL_OPEN then "wheel_bounty" else "rumble_bounty")',
					'send(if StationConfig.WHEEL_OPEN then "wheel_tower" else "rumble_tower")',
					"if StationConfig.WHEEL_OPEN then WheelMode.about(bounty.twist) else twist.about",
					'elseif StationConfig.WHEEL_OPEN then "Ten floors of one region"',
				}
			do
				expect(has(menu, text)).toBe(true)
			end
			expect(has(menu, 'send("rumble_bounty")') or has(menu, 'send("rumble_tower")')).toBe(false)
		end
	)

	it("gives each kind its own header, result and button, and the button asks what its result names", function()
		local stage = codeOf("src/stations-client/HudWheelStage.luau")
		for _, text in
			{
				-- the stage message: which header
				'if info and info.kind == "bounty" then',
				"DAILY BOUNTY  ·  {if twist then twist.name else tostring(info.twist)}",
				"small.Text = WheelMode.about(info.twist)",
				'elseif info and info.kind == "tower" then',
				"WEEKLY TOWER  ·  FLOOR {info.floor}",
				"small.Text = `region {info.stage}  ·  {info.level} of {info.levels}  ·  a loss ends the climb`",
				-- the round's end: which result, which button
				'if kind == "campaign" then\n\t\t\t\t\tline.Text, small.Text, again.Text = verdict(done)',
				"modeVerdict(done, kind, info.floor or 0)",
				'again.Text, againAsk = text, ask or "wheel_next"',
				"again.Visible = button ~= nil",
				'elseif kind == "campaign" then',
				"The server stopped answering: LEAVE ends it",
				-- what the button asks, and what a stage resets
				"request:InvokeServer(againAsk)",
				-- the late close, per kind
				'if mode == "campaign"',
				'elseif mode == "bounty" then "Too slow: the stage closed. Today\'s bounty is still open."',
				'else "Too slow: the stage closed and the climb ended. The floors you won still count."',
			}
		do
			expect(has(stage, text)).toBe(true)
		end
		expect(has(stage, 'InvokeServer("wheel_next")')).toBe(false) -- (the button asks `againAsk`, which a stage resets)
		expect(count(stage, 'againAsk = "wheel_next"')).toBe(3) -- the declaration, the verdict's default, a new stage
	end)

	it("counts no stars and banks no share in a bounty's or a climb's result, and keeps the campaign's own", function()
		local stage = codeOf("src/stations-client/HudWheelStage.luau")
		local modes = functionAt(stage, "local function modeVerdict(")
		for _, text in { "STAR", "stars", "banked", "settled", "region pay", "friend" } do
			expect(has(modes, text)).toBe(false)
		end
		expect(has(functionAt(stage, "local function verdict("), "STAR")).toBe(true)
		for _, text in
			{
				'if kind == "bounty" then\n\t\tif d.kind ~= "cleared" then',
				'return "BOUNTY LOST", "Nothing is lost: today\'s bounty is still there to try", "TRY AGAIN", "wheel_bounty"',
				'if p == nil then\n\t\t\treturn "BOUNTY WON", "Today\'s bounty was claimed already", nil, nil', -- (claimed: nothing to press)
				'return "BOUNTY WON", table.concat(parts, " · "), nil, nil', -- (won: claimed for the day, nothing to press)
				'if d.kind == "next" then\n\t\treturn `FLOOR {floor} CLEARED`, pay, "NEXT FLOOR", "wheel_next"\n\telseif d.kind == "cleared" then\n\t\treturn "TOP OF THE TOWER!", pay, "CLIMB AGAIN", "wheel_tower"\n\tend\n\treturn `THE CLIMB ENDS ON FLOOR {floor}`, pay, "CLIMB AGAIN", "wheel_tower"',
			}
		do
			expect(has(modes, text)).toBe(true)
		end
	end)

	it("offers the admin's two tests, each its own request, and refuses them mid-battle", function()
		local stage = codeOf("src/stations-client/HudWheelStage.luau")
		local flatStage = string.gsub(stage, "%s+", " ")
		expect(has(flatStage, '{ "Wheel Bounty (today\'s)", "wheel_bounty" },')).toBe(true) -- (P13d added the lesson's to the list)
		expect(has(flatStage, '{ "Wheel Tower (a climb)", "wheel_tower" },')).toBe(true)
		expect(has(flatStage, "startAside(ask[2])")).toBe(true)
		local aside = functionAt(stage, "local function startAside(")
		expect(has(aside, "if S.fighting then")).toBe(true)
		expect(has(aside, "request:InvokeServer(ask)")).toBe(true)
	end)

	it("reads the fields the server sends: its note, the prize and the stage message", function()
		local step = functionAt(codeOf(SERVER), "local function wheelStep(")
		expect(has(step, "return { bounty = prize, friend = friend }")).toBe(true)
		expect(
			has(step, "return { tower = { best = if t and t.week == week then t.best else 0, coins = paid.coins } }")
		).toBe(true)
		expect(
			has(
				codeOf("src/shared/RumbleCampaign.luau"),
				"{ coins = coins, xp = xp, samples = 0, train = hurry(p), card = cards[1] }"
			)
		).toBe(true)
		local modes = functionAt(codeOf("src/stations-client/HudWheelStage.luau"), "local function modeVerdict(")
		for _, text in
			{
				"note and note.bounty",
				"p.coins",
				"p.xp",
				"if p.train and p.train > 0 then",
				"if p.card then",
				"note and note.tower",
				"t.best",
				"if t.coins > 0 then",
			}
		do
			expect(has(modes, text)).toBe(true)
		end
		-- the stage message and the answer carry what the header and the result read (the host's, P12c)
		local rumble = codeOf("src/stations/Rumble.luau")
		local campaign = functionAt(rumble, "local function runOf(")
		for _, text in
			{
				"kind = c.kind,",
				"twist = if c.bounty then c.bounty.twist else nil,",
				"levels = WheelRun.LEVELS,",
				'floor = if c.kind == "tower" then WheelMode.floor(run) else nil,',
			}
		do
			expect(has(campaign, text)).toBe(true)
		end
		expect(has(functionAt(rumble, "function Rumble.wheelInput("), "note = note,")).toBe(true)
		local server = codeOf(SERVER)
		for _, ask in { "wheel_bounty", "wheel_tower", "wheel_next" } do
			expect(has(server, `{ask} = \{`)).toBe(true)
		end
	end)
end)

describe("The Wheel's chest and what is logged (decision 0199, P11c)", function()
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end
	local function count(source: string, text: string): number
		local n, at = 0, 1
		while true do
			local from, to = string.find(source, text, at, true)
			if from == nil then
				return n
			end
			n += 1
			at = (to :: number) + 1
		end
	end

	it("logs the Wheel campaign's losses, funnel steps and cleared regions as the card campaign's step does", function()
		local server = codeOf(SERVER)
		local wheel = functionAt(server, "local function wheelStep(")
		local card = functionAt(server, "local function campaignStep(")
		expect(count(wheel, "Analytics.event(")).toBe(2)
		expect(count(wheel, "Analytics.step(")).toBe(2) -- (the funnel's battles, and the lesson's intro win)
		-- the same names and arguments as the card campaign logs, so one dashboard reads both
		for _, text in
			{
				'Analytics.event(player, "RumbleLost", 1, `region {',
				'Analytics.event(player, "RegionCleared", 1, `region {',
				"`{sum} stars`)",
				"Analytics.step(player, Analytics.BATTLE + ",
			}
		do
			expect(has(wheel, text)).toBe(true)
			expect(has(card, text)).toBe(true)
		end
		for _, text in
			{
				'if info.out.kind == "next" and info.stage == 1 and note and note.banked then',
				"Analytics.step(player, Analytics.BATTLE + info.level)",
				'elseif info.out.kind == "cleared" and note and note.settled then',
				"for _, n in info.out.list do\n\t\t\tsum += n",
			}
		do
			expect(has(wheel, text)).toBe(true)
		end
		-- (a bounty and a climb log none of it: they are not the campaign)
		local from = string.find(wheel, 'if info.kind == "bounty" then', 1, true) :: number -- (after the lesson's own branch)
		local aside = string.sub(wheel, from, string.find(wheel, "elseif not won then", 1, true) :: number)
		expect(has(aside, "Analytics.event(") or has(aside, "Analytics.step(")).toBe(false)
	end)

	it("pays the Wheel's chest in reel cards and the card combat's in cards, each by its own call", function()
		local pay = codeOf("src/shared/WheelPay.luau")
		for _, text in
			{
				"local CHEST: RumbleCampaign.Chest = {",
				"roll = ReelCards.chest,",
				"StationProgress.addReels(p, cards)",
				"RumbleCampaign.settle(q, stage, out.list, state, friend, CHEST)",
			}
		do
			expect(has(pay, text)).toBe(true)
		end
		expect(has(pay, "StationProgress.addCards")).toBe(false)
		-- the card combat's own step settles with no chest of its own: its cards stay the old kinds
		local card = functionAt(codeOf(SERVER), "local function campaignStep(")
		expect(has(card, "RumbleCampaign.settle(q, stage, stars, state, friend)")).toBe(true)
		local settle = functionAt(codeOf("src/shared/RumbleCampaign.luau"), "function RumbleCampaign.settle(")
		for _, text in
			{
				"\tchest: Chest?",
				"if chest then\n\t\tout.cards, rng = chest.roll(stage, n, rng)\n\t\tchest.add(p, out.cards)\n\telse",
				"StationProgress.addCards(p, won)",
			}
		do
			expect(has(settle, text)).toBe(true)
		end
	end)

	it("shows the reel cards a boss's chest held by name, not a count", function()
		local stage = codeOf("src/stations-client/HudWheelStage.luau")
		local verdict = functionAt(stage, "local function verdict(")
		for _, text in
			{
				"for _, id in settled.cards do",
				"table.insert(names, ReelCards.name(id))",
				"region pay +{settled.coins} coins",
				'(if #names > 0 then `, cards: {table.concat(names, ", ")}` else "")',
			}
		do
			expect(has(verdict, text)).toBe(true)
		end
		expect(has(verdict, "#settled.cards")).toBe(false)
	end)
end)

describe("The Wheel's fighters wear the saved reel cards (decision 0199, P11d)", function()
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end

	it("makes every level of a campaign, a bounty and a climb from the save's cards, read by the server", function()
		local rumble = codeOf("src/stations/Rumble.luau")
		local server = codeOf(SERVER)
		-- (the level's one maker takes the cards on to the fit)
		expect(has(functionAt(rumble, "local function levelOf("), "WheelRun.level(run, team, titan, reels)")).toBe(true)
		-- (the campaign's first level, and the first of a bounty or a climb)
		local campaign = functionAt(rumble, "function Rumble.wheelCampaign(")
		expect(
			has(
				campaign,
				"away: (player: Player) -> (),\n\treels: { [string]: number }?,\n\tassist: boolean?\n): (boolean, string?)"
			)
		).toBe(true)
		expect(has(campaign, "levelOf(run, team, titan, reels, assist)")).toBe(true)
		local mode = functionAt(rumble, "function Rumble.wheelMode(")
		expect(has(mode, "lv, bounty, run = WheelMode.bountyLevel(p, day, team, titan)")).toBe(true) -- (which reads p.reels)
		expect(has(mode, "WheelRun.level(run, team, titan, p.reels)")).toBe(true)
		expect(has(codeOf("src/shared/WheelMode.luau"), "WheelRun.level(run, team, titan, p.reels)")).toBe(true)
		-- (every later level: the cards as the save has them now, so the ones a boss just paid are worn at once)
		local nextLevel = functionAt(rumble, "function Rumble.wheelNext(")
		expect(
			has(nextLevel, "function Rumble.wheelNext(player: Player, reels: { [string]: number }?, assist: boolean?)")
		).toBe(true)
		expect(has(nextLevel, "levelOf(run, W.owned, W.titan, reels, assist)")).toBe(true)
		-- (the server reads the save's cards in the three places and takes no argument for them from the client)
		expect(
			has(server, "end, wheelStep, fresh == 1, toPortal, ReelCards.owned(copy.reels, copy.cards), copy.assist)")
		).toBe(true) -- (the view of the reel cards and the old cards' worth, P15b)
		expect(has(server, "Rumble.wheelNext(player, ReelCards.owned(copy.reels, copy.cards), copy.assist)")).toBe(true)
		local aside = functionAt(server, "local function wheelAside(")
		expect(has(aside, 'Rumble.wheelMode(player, if tower then "tower" else "bounty", p, day, team, titan, arena')).toBe(
			true
		)
		expect(has(aside, "local p = StationProgress.sanitize(saves.get(player) :: any, now)")).toBe(true)
		expect(
			has(
				server,
				"wheel_campaign = {\n\t\t\targs = {\n\t\t\t\tPayload.int({ min = 1, max = #RumbleData.STAGES }),\n\t\t\t\tPayload.optional(Payload.int({ min = 0, max = 1 })),\n\t\t\t},"
			)
		).toBe(true)
		expect(
			has(
				server,
				'wheel_next = {\n\t\t\targs = {},\n\t\t\thandler = function(player)\n\t\t\t\tif not (StationConfig.WHEEL_OPEN or isAdmin(player)) then\n\t\t\t\t\treturn false, "admin"\n\t\t\t\tend\n\t\t\t\tlocal save = saves.get(player)'
			)
		).toBe(true) -- (the gate first, then the save is read)
		expect(has(server, "wheel_bounty = {\n\t\t\targs = {},")).toBe(true)
		expect(has(server, "wheel_tower = {\n\t\t\targs = {},")).toBe(true)
	end)

	it("leaves the admin's previews on the plain fighters", function()
		local rumble = codeOf("src/stations/Rumble.luau")
		local preview = functionAt(rumble, "function Rumble.wheel(")
		expect(has(preview, "WheelShow.setup(team, titan, foes)")).toBe(true)
		expect(has(preview, "reels")).toBe(false)
		expect(has(codeOf("src/shared/WheelShow.luau"), "ReelCards")).toBe(false)
	end)
end)

describe("The Wheel's lesson is the intro's battle (decision 0199, P13c)", function()
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end
	local function flat(
		source: string
	): string -- (one line, one space between words: how stylua wraps it does not matter)
		return (string.gsub(source, "%s+", " "))
	end

	it("stands the lesson on the Wheel stage and reads and writes no kept run", function()
		local rumble = codeOf("src/stations/Rumble.luau")
		local lesson = functionAt(rumble, "function Rumble.wheelLesson(")
		expect(has(lesson, "local lv = WheelRun.assisted(WheelLesson.level(team, titan), assist)")).toBe(true) -- (plain: the cards are not worn)
		expect(has(lesson, "judgeOf(lv)")).toBe(true)
		expect(has(lesson, 'kind = "lesson",')).toBe(true)
		expect(has(lesson, "W.campaign = c")).toBe(true)
		expect(has(lesson, "arm(W)")).toBe(true)
		expect(has(lesson, "reels")).toBe(false)
		expect(has(lesson, "kept")).toBe(false)
		expect(has(lesson, "remember")).toBe(false)
		-- (a kept run is only written for a campaign's own level, so nothing the lesson does can lose one)
		expect(has(flat(functionAt(rumble, "local function remember(")), 'if c.kind ~= "campaign" then return')).toBe(
			true
		)
	end)

	it("ends the lesson on its own verdict: no round cap, never a loss", function()
		local rumble = codeOf("src/stations/Rumble.luau")
		local input = flat(functionAt(rumble, "function Rumble.wheelInput("))
		expect(
			has(
				input,
				'local verdict = if c.kind == "lesson" then WheelLesson.verdict(rules) else WheelRun.verdict(rules)'
			)
		).toBe(true)
		expect(has(input, "WheelMode.outcome(c.kind, c.run, verdict, rules.stats, WheelRun.shares(rules), now)")).toBe(
			true
		)
	end)

	it("saves the win only once the Wheel is open, once, through finishLesson", function()
		local step = flat(functionAt(codeOf(SERVER), "local function wheelStep("))
		local branch = string.sub(step, 1, string.find(step, 'if info.kind == "bounty" then', 1, true) :: number)
		expect(has(branch, 'if info.kind == "lesson" then')).toBe(true)
		expect(
			has(
				branch,
				'local copy = if save and StationConfig.WHEEL_OPEN and info.out.kind == "lesson" then StationProgress.sanitize(save, os.time()) else nil'
			)
		).toBe(true)
		expect(has(branch, "if copy == nil or copy.lesson then return { lesson = true, saved = false } end")).toBe(true)
		expect(has(branch, "return (StationIntro.finishLesson(q))")).toBe(true)
		expect(has(branch, "local first = not copy.intro")).toBe(true)
		expect(has(branch, "Analytics.step(player, Analytics.INTRO_WON)")).toBe(true)
		-- (in this order: the gate that saves nothing comes before the save, and the reason is set only where coins are given)
		local gate = string.find(branch, "if copy == nil or copy.lesson then", 1, true) :: number
		local save = string.find(branch, "saves.apply(player", 1, true) :: number
		expect(gate < save).toBe(true)
		expect(
			has(branch, 'if first then Analytics.step(player, Analytics.INTRO_WON) Analytics.because(player, "intro")')
		).toBe(true)
		local _, becauses = string.gsub(branch, "Analytics.because", "")
		expect(becauses).toBe(1)
		-- (it pays through nothing but the intro: no bank, no settle, no claim)
		for _, text in { "WheelPay", "RumbleCampaign", "coins +=", "StationProgress.give", "addReels" } do
			expect(has(branch, text)).toBe(false)
		end
	end)

	it("starts the lesson for the intro's request from the flip on, and the card battle before it", function()
		local server = codeOf(SERVER)
		local intro = flat(functionAt(server, "local function introWheel("))
		for _, text in
			{
				'if partyOf[player] then return false, "in_run"',
				'elseif Rumble.wheelBusy(player) then return false, "in_battle"',
				"Rumble.wheelLesson(player, team, #team, arena, function(payload)",
				"StationIntro.team()",
				"end, wheelStep, toPortal, assist)",
			}
		do
			expect(has(intro, text)).toBe(true)
		end
		local request = string.sub(server, string.find(server, "\t\tintro = {\n", 1, true) :: number)
		request = flat(string.sub(request, 1, string.find(request, "\n\t\t},\n", 1, true) :: number))
		expect(
			has(
				request,
				"if StationConfig.WHEEL_OPEN then ok, why = introWheel(player) else ok, why = introRumble(player, won) end"
			)
		).toBe(true)
		expect(
			has(
				request,
				"apply(player, if StationConfig.WHEEL_OPEN then StationIntro.finishLesson else StationIntro.finish)"
			)
		).toBe(true)
		-- (the gates come before the stage makes way, so a refused start leaves what is on as it was)
		local busy = string.find(intro, "Rumble.wheelBusy(player)", 1, true) :: number
		local way = string.find(intro, "rumbleOut(player)", 1, true) :: number
		expect(busy < way).toBe(true)
		-- (the client's mirror has no round cap for the lesson, which the server's has none of either)
		local round = flat(codeOf("src/stations-client/WheelRound.luau"))
		expect(has(round, "elseif run.round > ROUND_CAP and not show.lesson then")).toBe(true)
		-- (the card battle is still there, for the days before the flip)
		expect(has(server, "local function introRumble(")).toBe(true)
	end)

	it("gives admins their own request, with no argument, and no one else", function()
		local server = flat(codeOf(SERVER))
		expect(
			has(
				server,
				'wheel_lesson = { args = {}, handler = function(player) if not isAdmin(player) then return false, "admin" end return introWheel(player) end, },'
			)
		).toBe(true)
	end)

	it("is in the place the game is built from", function()
		local project = fs.readFile("stations.project.json")
		expect(has(project, '"WheelLesson": { "$path": "src/shared/WheelLesson.luau" }')).toBe(true)
	end)
end)

describe("The Wheel's lesson on the screen (decision 0199, P13d)", function()
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end
	local function flat(source: string): string
		return (string.gsub(source, "%s+", " "))
	end
	local STAGE = "src/stations-client/HudWheelStage.luau"
	local INTRO = "src/stations-client/HudIntro.luau"
	local ROUND = "src/stations-client/WheelRound.luau"

	it("has words for every step of the lesson, and for nothing else", function()
		local WheelLesson = require("../src/shared/WheelLesson")
		local stage = codeOf(STAGE)
		local from = string.find(stage, "local LESSON_WORDS", 1, true) :: number
		local block = string.sub(stage, from, string.find(stage, "\n}\n", from, true) :: number)
		for _, s in WheelLesson.STEPS do
			expect(has(block, `\n\t{s.id} = "`)).toBe(true)
		end
		local _, entries = string.gsub(block, '\n\t%w+ = "', "")
		expect(entries).toBe(#WheelLesson.STEPS)
	end)

	it("asks the stage before each of the person's inputs, and shows a step only on the lesson", function()
		local round = flat(codeOf(ROUND))
		local ask = string.find(round, "hooks.asking(run.phase)", 1, true) :: number
		local input = string.find(round, "play.ask(run, name)", 1, true) :: number
		expect(ask < input).toBe(true)
		local stage = flat(codeOf(STAGE))
		expect(
			has(stage, 'local function asking(phase: string) if info == nil or info.kind ~= "lesson" then return end')
		).toBe(true)
		expect(has(stage, "local id = WheelLesson.step(phase, taught) if id then taught[id] = true")).toBe(true) -- (a step is shown once)
		expect(has(stage, "asking = asking,")).toBe(true)
		expect(has(stage, "taught, notePhase, noteBox.Visible = {}, nil, false")).toBe(true) -- (every stage teaches afresh)
	end)

	it("says the lesson won, hands the player to the Professor, and starts itself", function()
		local stage = flat(codeOf(STAGE))
		expect(has(stage, 'if kind == "lesson" then if done then')).toBe(true)
		expect(
			has(
				stage,
				'line.Text, small.Text, again.Visible = "LESSON WON", "Well done! You know the Wheel", false Hud.lessonWon()'
			)
		).toBe(true)
		expect(has(stage, 'if info and info.kind == "lesson" then begin(playHooks) end')).toBe(true)
		expect(has(stage, "WheelStage.enter(payload) if info and info.kind")).toBe(true)
		expect(has(stage, '{ "Wheel Lesson (the intro\'s)", "wheel_lesson" },')).toBe(true) -- (the admin's way in)
		expect(has(stage, "if Hud.lessonClosed then")).toBe(true) -- (a closed stage tells the Professor)
	end)

	it("keeps the card battle's teaching off the Wheel's lesson, and hands over only the intro's own", function()
		local intro = codeOf(INTRO)
		local begin = flat(functionAt(intro, "local function begin("))
		expect(has(begin, "if not StationConfig.WHEEL_OPEN then")).toBe(true)
		local guard = string.find(begin, "if not StationConfig.WHEEL_OPEN then", 1, true) :: number
		expect(guard < (string.find(begin, "teach = teachOf()", 1, true) :: number)).toBe(true)
		expect(guard < (string.find(begin, 'request:InvokeServer("intro", "fight", 0)', 1, true) :: number)).toBe(true)
		local won = flat(functionAt(intro, "function Hud.lessonWon("))
		expect(has(won, "if not S.lesson then")).toBe(true) -- (an admin's test or a left replay goes nowhere)
		local off = string.find(won, "S.lesson = false", 1, true) :: number
		expect(off < (string.find(won, 'request:InvokeServer("home")', 1, true) :: number)).toBe(true) -- (the closing stage must not ask again)
		expect(has(won, "Hud.tour()")).toBe(true)
		local closed = flat(functionAt(intro, "function Hud.lessonClosed("))
		expect(has(closed, "if not S.lesson then return end")).toBe(true)
		expect(has(closed, "S.lesson = false open() bubble(#BUBBLES)")).toBe(true)
	end)

	it("offers the owed lesson once a session, only once the Wheel is open and the tutorial is done", function()
		local intro = flat(codeOf(INTRO))
		expect(
			has(
				intro,
				"if StationConfig.WHEEL_OPEN and step == nil and not offered and not S.intro and not S.fighting then local calm = S.openName == nil and not S.fishing and os.clock() >= (S.hatchFree or 0) and not covered() if calm and StationIntro.lessonOwed(S.profile) then"
			)
		).toBe(true)
		expect(has(intro, "offered, owed, replaying, S.intro = true, true, true, true")).toBe(true) -- (a replay: Leave replay backs out)
		expect(has(intro, "says.Text = if owed then LESSON_BUBBLE else BUBBLES[n]")).toBe(true)
		expect(has(intro, "replaying, owed, S.intro, offer.Visible = false, false, false, false")).toBe(true) -- (leaving clears it)
	end)

	it("does not strand a player when the stage closes at the win, or before the request returns", function()
		-- (found by review) a LEAVE while the win's last moves still play: the judged win counts, as if the round had finished
		local stage = flat(codeOf(STAGE))
		expect(
			has(stage, 'if info and info.kind == "lesson" and done then Hud.lessonWon() elseif Hud.lessonClosed then')
		).toBe(true)
		local intro = codeOf(INTRO)
		-- (the stage's message and its close come while the request is answered: S.lesson is already on, and given back on a refusal)
		local begin = flat(functionAt(intro, "local function begin("))
		local on = string.find(begin, "S.lesson = StationConfig.WHEEL_OPEN", 1, true) :: number
		expect(on < (string.find(begin, 'request:InvokeServer("intro", "fight", 0)', 1, true) :: number)).toBe(true)
		expect(has(begin, "if not ok then S.lesson = false unteach()")).toBe(true)
		expect(has(begin, "elseif not S.lesson then return end")).toBe(true)
		-- (a win saved with the stage closed before it was told: the save message takes the player on to the tutorial)
		local closed = flat(functionAt(intro, "function Hud.lessonClosed("))
		expect(has(closed, "open() bubble(#BUBBLES) Hud.intro()")).toBe(true)
		local won = flat(functionAt(intro, "function Hud.lessonWon("))
		expect(has(won, 'if not request:InvokeServer("home") then request:InvokeServer("rumble_leave") end')).toBe(true)
	end)

	it("keeps the prompts to the deck's own words, and the hook to a person's round", function()
		local stage = flat(codeOf(STAGE))
		-- (the `lock` step is the screen's REDRAW MOVE, REDRAW CARD and LOCK IN)
		local views = codeOf("src/stations-client/WheelReelsView.luau")
		for _, word in { '"REDRAW MOVE"', '"REDRAW CARD"', '"LOCK IN"' } do
			expect(has(views, word)).toBe(true)
		end
		expect(
			has(stage, 'lock = "Not happy with the roll? Redraw the move or the card (once a round), or lock it in."')
		).toBe(true)
		-- (the hook is the person's deck's: the bot's `watchHooks` has none, and the call is inside `if play then`)
		expect(has(stage, "local playHooks: WheelRound.Hooks = { asking = asking,")).toBe(true)
		local round = flat(codeOf(ROUND))
		expect(
			has(
				round,
				"if play then if hooks.asking then hooks.asking(run.phase) end local input = play.ask(run, name)"
			)
		).toBe(true)
	end)
end)

describe("The Wheel on a gamepad (decision 0199, P14a)", function()
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end
	local function flat(source: string): string
		return (string.gsub(source, "%s+", " "))
	end
	local PLAY = "src/stations-client/WheelPlay.luau"
	local VIEWS = { "src/stations-client/WheelPlanView.luau", "src/stations-client/WheelReelsView.luau" }

	it("hands every view only actions the deck's key table makes", function()
		local play = codeOf(PLAY)
		local from = string.find(play, "local KEY_ACTION", 1, true) :: number
		local block = string.sub(play, from, string.find(play, "} :: ", from, true) :: number)
		local made: { [string]: boolean } = {}
		for name in string.gmatch(block, '= "(%w+)"') do
			made[name] = true
		end
		for _, view in VIEWS do
			for name in string.gmatch(codeOf(view), 'k == "(%w+)"') do
				expect(made[name]).toBe(true) -- (a view that waits for an action nothing sends would be dead code)
			end
		end
	end)

	it("gives a pad every way round the order board and the targets, and one place to bind them", function()
		local play = codeOf(PLAY)
		-- (the D-pad is also the QTE's arrows, as "L" and "R": the deck's table must have its own entries)
		for code, action in
			{
				DPadLeft = "left",
				DPadRight = "right",
				ButtonL1 = "prev",
				ButtonR1 = "next",
				ButtonA = "go",
				ButtonX = "r",
				ButtonY = "c",
				ButtonB = "s",
			}
		do
			expect(has(play, `[Enum.KeyCode.{code}] = "{action}"`)).toBe(true)
		end
		expect(
			has(
				flat(play),
				"BindActionAtPriority( KEYS, onKey, false, Enum.ContextActionPriority.High.Value + 10, unpack(BOUND) )"
			)
		).toBe(true) -- (the one list the binder takes, made from the tables)
		local plan = flat(codeOf(VIEWS[1]))
		expect(has(plan, 'k == "prev" or k == "next"')).toBe(true)
		-- (the aim walks both ways over the rings that can be seen, and takes the highlighted one: a target with no model
		-- has no ring, so the index is the ring's, not the list's)
		expect(has(plan, 'elseif k == "left" or k == "prev" or k == "right" or k == "next" then walk(')).toBe(true)
		expect(has(plan, "at = WheelShow.cycle(at, dir, #rings) if rings[at].btn.Visible then focus = at")).toBe(true)
		expect(has(plan, "selected = order[WheelShow.cycle(")).toBe(true) -- (and the order board's choice)
		expect(has(plan, "pick(if rings[focus] then rings[focus].t else aimList[1])")).toBe(true) -- (starts on the first)
		expect(has(plan, "focus = 1 paintRings()")).toBe(true)
	end)

	it(
		"lets a pad start, go on and leave the stage, with the deck's own binding keeping A and the rest in a round",
		function()
			local stage = flat(codeOf("src/stations-client/HudWheelStage.luau"))
			-- (Select is not held to `processed`, which it must always get a player out of; A is, and waits out the verdict's first moments)
			expect(
				has(
					stage,
					"UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean) if not gui.Enabled then return"
				)
			).toBe(true)
			expect(has(stage, "input.KeyCode == Enum.KeyCode.ButtonSelect then leaveNow()")).toBe(true)
			expect(
				has(
					stage,
					"input.KeyCode == Enum.KeyCode.ButtonA and not processed and os.clock() - askedAt > 0.6 then"
				)
			).toBe(true)
			expect(has(stage, "if again.Visible then againNow() elseif play.Visible then begin(playHooks)")).toBe(true)
			-- (the engine's own selection of a button must not fire it as well as A)
			expect(
				has(
					stage,
					"leave.Selectable, play.Selectable, watch.Selectable, again.Selectable = false, false, false, false"
				)
			).toBe(true)
			-- (a level that is still on asks SURE? before it goes, as the card battle's LEAVE does; a result on the screen leaves at once)
			expect(
				has(
					stage,
					'if (kind == "campaign" or kind == "lesson") and done == nil and not sure then sure, leave.Text = true, "SURE?"'
				)
			).toBe(true)
			expect(has(stage, 'leave = Style.button(gui, "LEAVE", leaveNow,')).toBe(true) -- (the button and Select are one function)
			expect(has(stage, "elseif leaving then return end leaving = true")).toBe(true)
			-- (the Professor's own Select yields to the stage while the Wheel's lesson is on, so one press is not two)
			local intro = flat(codeOf("src/stations-client/HudIntro.luau"))
			expect(has(intro, "key == Enum.KeyCode.ButtonSelect and not (StationConfig.WHEEL_OPEN and S.lesson) then")).toBe(
				true
			)
			expect(has(stage, "UserInputService.PreferredInput == Enum.PreferredInput.Gamepad")).toBe(true) -- (the hint is the pad's only)
		end
	)
end)

describe("The Wheel's stage is calm when asked (decision 0199, P14c)", function()
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end
	local function flat(source: string): string
		return (string.gsub(source, "%s+", " "))
	end
	local DIR = "src/stations-client/"

	it(
		"sets the stage's calm from the player's setting as the stage opens, and honours it in the sway and the bob",
		function()
			local stage = flat(codeOf(DIR .. "HudWheelStage.luau"))
			expect(
				has(
					stage,
					"WheelStage.setCalm(WheelShow.calm(S.profile, GuiService.ReducedMotionEnabled)) WheelStage.enter(payload)"
				)
			).toBe(true)
			local view = flat(codeOf(DIR .. "WheelStage.luau"))
			expect(
				has(view, "function WheelStage.calm(): boolean return R.calm or GuiService.ReducedMotionEnabled end")
			).toBe(true)
			expect(has(view, "function WheelStage.setCalm(on: boolean) R.calm = on end")).toBe(true)
			expect(has(view, "if base == nil or WheelStage.calm() then return end local t = os.clock() - R.still")).toBe(
				true
			) -- (no sway)
			local plan = flat(codeOf(DIR .. "WheelPlanView.luau"))
			expect(has(plan, "-38 + (if WheelStage.calm() then 0 else 5 * math.sin(now * 8))")).toBe(true) -- (no bob)
		end
	)

	it("has no other moving, bobbing or flashing effect than the ones that ask: a new one must decide", function()
		-- Each file's count of the marks of a time-driven effect (a sine of the clock or geometry, a tween, a started tween, a
		-- per-frame connection). A new effect changes a count and fails this: read WheelStage.calm() in it (reduce the
		-- flashing, shaking, bobbing and pulsing, as the sway and the bob do), then change the count here.
		-- WheelStage: the sway (asks) and the camera's own geometry; WheelPlanView: the bob (asks); WheelQteView: the ring's geometry;
		-- WheelActors: a model's lunge and a floating word (movement, not shaking or flashing); WheelPlay: the QTE's clock;
		-- HudWheelStage: the buttons and the hint; HudWheelLab: the admin's lab.
		local MARKS = { "math.sin(", "TweenService", ":Play()", "RenderStepped", "Heartbeat" }
		local WANT: { [string]: string } = {
			WheelStage = "4 3 1 0 0",
			WheelActors = "0 6 4 0 0",
			WheelPlanView = "1 0 0 0 0",
			WheelPlay = "0 0 0 1 0",
			WheelQteView = "1 0 0 0 0",
			WheelReelsView = "0 0 0 0 0",
			WheelRound = "0 0 0 0 0",
			WheelHudKit = "0 0 0 0 0",
			HudWheelStage = "0 0 0 0 1",
			HudWheelLab = "0 0 0 1 0",
		}
		for file, want in WANT do
			local code = codeOf(DIR .. file .. ".luau")
			local counts = {}
			for _, mark in MARKS do
				local n, at = 0, 1
				while true do
					local i = string.find(code, mark, at, true)
					if i == nil then
						break
					end
					n += 1
					at = i + #mark
				end
				table.insert(counts, tostring(n))
			end
			expect(`{file} {table.concat(counts, " ")}`).toBe(`{file} {want}`)
		end
	end)
end)

describe("The Wheel's QTE takes a swipe anywhere on a touch screen (decision 0199, P14d)", function()
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end
	local function flat(source: string): string
		return (string.gsub(source, "%s+", " "))
	end
	local DIR = "src/stations-client/"

	it("shares one way of taking presses between the QTE's box and the screen's zone", function()
		local view = flat(codeOf(DIR .. "WheelQteView.luau"))
		expect(has(view, "function WheelQteView.bind(area: GuiButton, input: Input)")).toBe(true)
		expect(
			has(
				view,
				"local d = WheelShow.swipe(i.Position.X - from.X, i.Position.Y - from.Y, SWIPE) if d then input.dir(d) end"
			)
		).toBe(true)
		expect(has(view, "area.Parent = root WheelQteView.bind(area, input)")).toBe(true) -- (the box's own)
		expect(has(view, "input.tap()")).toBe(true)
		expect(has(view, "input.release()")).toBe(true)
		expect(has(view, "math.abs(dx)")).toBe(false) -- (no second copy of the direction rule)
	end)

	it(
		"puts a zone over the whole screen, behind everything, only while a QTE is up and only on a touch screen",
		function()
			local play = flat(codeOf(DIR .. "WheelPlay.luau"))
			expect(
				has(
					play,
					'zone.Name, zone.Size, zone.BackgroundTransparency, zone.Text = "SwipeZone", UDim2.fromScale(1, 1), 1, ""'
				)
			).toBe(true)
			expect(
				has(
					play,
					"zone.AutoButtonColor, zone.ZIndex, zone.Visible, zone.Selectable = false, -5, false, false zone.Parent = gui"
				)
			).toBe(true)
			expect(has(play, 'zone.Visible = which == "qte" and Style.touch()')).toBe(true)
			expect(has(play, "local view = WheelQteView.new(holder, presses) WheelQteView.bind(zone, presses)")).toBe(
				true
			)
		end
	)
end)

describe("The Wheel's access settings, the request and the switches (decision 0199, P14b)", function()
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end
	local function flat(source: string): string
		return (string.gsub(source, "%s+", " "))
	end
	local HUD = "src/stations-client/Hud.client.luau"

	it("has one request for them, two true-or-false values, that sets both in the save and nothing else", function()
		local server = flat(codeOf(SERVER))
		expect(
			has(
				server,
				"access = { args = { Payload.boolean(), Payload.boolean() }, handler = function(player, assist: boolean, calm: boolean) return apply(player, function(p) return StationProgress.setAccess(p, assist, calm) end) end, },"
			)
		).toBe(true)
		-- (the sound request is as it was)
		expect(
			has(
				server,
				"args = { Payload.int({ min = 0, max = 10 }), Payload.int({ min = 0, max = 10 }), Payload.boolean() },"
			)
		).toBe(true)
	end)

	it("puts the two switches on the Sound panel, which scrolls, and asks the server with both values", function()
		local hud = flat(codeOf(HUD))
		local from = string.find(hud, "local panel = Style.panel(nav, UDim2.fromOffset(232, 268))", 1, true) :: number
		local head = string.sub(hud, from, string.find(hud, 'Style.text(list, "Sound"', from, true) :: number)
		expect(has(head, 'local list = Instance.new("ScrollingFrame")')).toBe(true) -- (the Sound panel's own list, not the Visit panel's)
		expect(has(head, "list.AutomaticCanvasSize, list.CanvasSize = Enum.AutomaticSize.Y, UDim2.new()")).toBe(true)
		expect(has(hud, 'p.assist, p.calm = assist, calm drawSound() end request:InvokeServer("access", assist, calm)')).toBe(
			true
		) -- (at once, then the server)
		expect(has(hud, "setAccess(not (p and p.assist == true), p ~= nil and p.calm == true)")).toBe(true)
		expect(has(hud, "setAccess(p ~= nil and p.assist == true, not (p and p.calm == true))")).toBe(true)
		expect(has(hud, 'assistButton.Text = if p and p.assist then "Wide QTE timing: ON" else "Wide QTE timing: off"')).toBe(
			true
		)
		expect(has(hud, 'calmButton.Text = if p and p.calm then "Calm Wheel: ON" else "Calm Wheel: off"')).toBe(true)
		expect(has(hud, "Style.volumes(now.music, now.effects, now.mute, steps) drawSound() end")).toBe(true) -- (a profile from the server redraws the switches)
		-- (a phone's panel keeps the height it had; a desk's has room for the two)
		expect(has(hud, "panel.Size = UDim2.fromOffset(232, if small then 268 else 376)")).toBe(true)
	end)
end)

describe("The Wheel's QTE assist is the save's, read by the host (decision 0199, P14b)", function()
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end
	local function flat(source: string): string
		return (string.gsub(source, "%s+", " "))
	end

	it("sets it on every level the host stands, from the save and once when the level is stood", function()
		local rumble = codeOf("src/stations/Rumble.luau")
		-- (a campaign level, the first and every one after it: the one maker)
		local maker = flat(functionAt(rumble, "local function levelOf("))
		expect(has(maker, "assist: boolean? ): (WheelRun.Level?, WheelJudge.Judge?, number, string?)")).toBe(true)
		expect(has(maker, "WheelRun.assisted(lv, assist) local judge, roundSeed, why = judgeOf(lv)")).toBe(true)
		-- (a bounty and a climb: the sanitized save is the profile the host is given)
		local mode = flat(functionAt(rumble, "function Rumble.wheelMode("))
		expect(has(mode, "WheelRun.assisted(lv, p.assist) local judge, roundSeed, why = judgeOf(lv)")).toBe(true)
		-- (the lesson)
		local lesson = flat(functionAt(rumble, "function Rumble.wheelLesson("))
		expect(has(lesson, "assist: boolean? ): (boolean, string?)")).toBe(true)
		expect(
			has(
				lesson,
				"WheelRun.assisted(WheelLesson.level(team, titan), assist) local judge, roundSeed, why = judgeOf(lv)"
			)
		).toBe(true)
	end)

	it("takes it from the sanitized save on the server and from nothing the client sends", function()
		local server = flat(codeOf(SERVER))
		-- (the lesson's start)
		local intro = flat(functionAt(codeOf(SERVER), "local function introWheel("))
		expect(
			has(
				intro,
				"local save = saves.get(player) local assist = save ~= nil and StationProgress.sanitize(save, os.time()).assist"
			)
		).toBe(true)
		-- (every next level: the copy of the save the request already reads the cards from; the campaign's start is pinned with the cards)
		expect(
			has(
				server,
				"local copy = StationProgress.sanitize(save, os.time()) return Rumble.wheelNext(player, ReelCards.owned(copy.reels, copy.cards), copy.assist)"
			)
		).toBe(true)
		-- (no request of the Wheel takes an argument for it: the campaign's two are the region and the fresh start, the others
		-- take none, and each handler's parameters are the player and those)
		expect(
			has(
				server,
				"wheel_campaign = { args = { Payload.int({ min = 1, max = #RumbleData.STAGES }), Payload.optional(Payload.int({ min = 0, max = 1 })), }, handler = function(player, stage: number, fresh: number?)"
			)
		).toBe(true)
		for _, name in { "wheel_lesson", "wheel_bounty", "wheel_tower", "wheel_next" } do
			expect(has(server, name .. " = { args = {}, handler = function(player)")).toBe(true)
		end
	end)

	it("leaves the admin's stage preview as it was: plain, with no level and no save", function()
		local rumble = codeOf("src/stations/Rumble.luau")
		local preview = flat(functionAt(rumble, "function Rumble.wheel("))
		expect(has(preview, "WheelJudge.new(setup.fighters, setup.fight, roundSeed, clock())")).toBe(true)
		expect(has(preview, "assist")).toBe(false)
	end)
end)

describe("The War Map starts the Wheel's region once the Wheel is open (decision 0199, P15a)", function()
	local function has(source: string, text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end
	local function flat(source: string): string
		return (string.gsub(source, "%s+", " "))
	end

	it("sends the Wheel's request from the region's launch button, with no items, and the card's before", function()
		local menu = flat(codeOf("src/stations-client/HudWaveMenu.luau"))
		expect(
			has(
				menu,
				'local started = if StationConfig.WHEEL_OPEN then send("wheel_campaign", n) else send("rumble_campaign", n, table.concat(ids, ","))'
			)
		).toBe(true)
		expect(has(menu, "if started then show(nil) end")).toBe(true)
		expect(has(menu, "RumbleCampaign.unlocks(S.profile.best).items and not StationConfig.WHEEL_OPEN then")).toBe(
			true
		) -- (no items on the Wheel)
		expect(has(menu, "local run = if ok and not StationConfig.WHEEL_OPEN then RumbleCampaign.kept(")).toBe(true) -- (its kept run is not the save's)
		expect(
			has(
				menu,
				'if StationConfig.WHEEL_OPEN then "Wheel Duel · spin the reels, time the hits, your own team" else "Rumble Turns · turn by turn, your own team"'
			)
		).toBe(true)
		-- (the bounty and tower cards were switched the same way in P12d, and the pin on them is the one that was)
		expect(has(menu, 'send(if StationConfig.WHEEL_OPEN then "wheel_bounty" else "rumble_bounty")')).toBe(true)
		expect(has(menu, 'send(if StationConfig.WHEEL_OPEN then "wheel_tower" else "rumble_tower")')).toBe(true)
	end)

	it(
		"ends the tutorial's map step and logs the battle when a Wheel region starts, as the card campaign's start does",
		function()
			local server = flat(codeOf(SERVER))
			expect(
				has(
					server,
					'if started then if at == "map" then Analytics.because(player, "intro") apply(player, StationIntro.advance) end Analytics.step(player, Analytics.BATTLE) end return started, no'
				)
			).toBe(true)
			-- (the card campaign's own start, which the Wheel's matches)
			expect(
				has(
					server,
					'if started then campaignKeep(player) if at == "map" then Analytics.because(player, "intro") apply(player, StationIntro.advance) end Analytics.step(player, Analytics.BATTLE) end return started, no'
				)
			).toBe(true)
			-- (the Wheel's start still lets the map step through, and refuses the others while the tutorial is on)
			expect(
				has(
					server,
					'if at ~= nil and at ~= "map" then return false, "tutorial" end local ok, why = RumbleCampaign.canStart(copy, stage)'
				)
			).toBe(true)
		end
	)
end)

describe(
	"The old cards are what a person wears on the Wheel, and the card combat starts no more once it is open (decision 0199, P15b)",
	function()
		local function has(source: string, text: string): boolean
			return string.find(source, text, 1, true) ~= nil
		end
		local function flat(source: string): string
			return (string.gsub(source, "%s+", " "))
		end
		local function count(source: string, text: string): number
			local n, from = 0, 1
			while true do
				local at = string.find(source, text, from, true)
				if at == nil then
					return n
				end
				n += 1
				from = at + #text
			end
		end

		it(
			"hands the host the reel cards and the old cards' worth added up, for a region, the next level, a bounty and a tower",
			function()
				local server = flat(codeOf(SERVER))
				expect(has(server, "toPortal, ReelCards.owned(copy.reels, copy.cards), copy.assist)")).toBe(true) -- (a region)
				expect(
					has(server, "return Rumble.wheelNext(player, ReelCards.owned(copy.reels, copy.cards), copy.assist)")
				).toBe(true)
				local aside = flat(functionAt(codeOf(SERVER), "local function wheelAside("))
				expect(has(aside, "p.reels = ReelCards.owned(p.reels, p.cards)")).toBe(true) -- (the copy wheelMode reads: not saved)
				-- (before the host takes the profile, and after the copy is made)
				local made = string.find(aside, "local p = StationProgress.sanitize(", 1, true) :: number
				local owned = string.find(aside, "p.reels = ReelCards.owned(", 1, true) :: number
				local host = string.find(aside, "return Rumble.wheelMode(", 1, true) :: number
				expect(made < owned and owned < host).toBe(true)
				-- (every read of a reel count in the server is one of these three: a fourth would have to be added here too)
				expect(count(server, ".reels")).toBe(4)
				expect(count(server, "ReelCards.owned(")).toBe(3)
				expect(has(server, 'local ReelCards = require(Shared:WaitForChild("ReelCards"))')).toBe(true)
			end
		)

		it(
			"writes nothing back: the view is built in the server's copies and none of them goes to a save call",
			function()
				local server = flat(codeOf(SERVER))
				expect(count(server, "= ReelCards.owned(")).toBe(1) -- (the one assignment, on the bounty's and tower's own copy)
				local aside = flat(functionAt(codeOf(SERVER), "local function wheelAside("))
				expect(has(aside, "saves.apply(")).toBe(false) -- (the copy the host reads is never handed to a save)
				expect(has(aside, "StationProgress.addReels(")).toBe(false)
			end
		)

		it("starts no card campaign, bounty or tower once the Wheel is open, for anyone", function()
			local start = flat(functionAt(codeOf(SERVER), "local function campaignStart("))
			expect(
				has(
					start,
					'if StationConfig.WHEEL_OPEN then return false, "wheel" elseif not (StationConfig.RUMBLE_OPEN or isAdmin(player)) then return false, "admin"'
				)
			).toBe(true)
			-- (the card combat's three starts, and which each is: this gate's function, the intro's battle, and the admin's test)
			local server = flat(codeOf(SERVER))
			expect(count(server, "Rumble.start(")).toBe(3)
			expect(count(start, "Rumble.start(")).toBe(1)
			expect(count(flat(functionAt(codeOf(SERVER), "local function introRumble(")), "Rumble.start(")).toBe(1)
			local test = string.find(server, "rumble_start = {", 1, true) :: number
			local testStart = string.find(server, "Rumble.start(", test, true) :: number
			local testGate =
				string.find(server, 'if not isAdmin(player) then return false, "admin"', test, true) :: number
			expect(testGate < testStart and testStart - test < 1500).toBe(true) -- (the third is the admin-only test battle)
			-- (the client says why a refused start was refused)
			expect(
				has(
					flat(codeOf("src/stations-client/Hud.client.luau")),
					'wheel = "The campaign has moved to the Wheel: open the War Map again",'
				)
			).toBe(true)
		end)

		it("keeps the flag where it was: the flip is its own change", function()
			expect(StationConfig.WHEEL_OPEN).toBe(false)
		end)
	end
)
