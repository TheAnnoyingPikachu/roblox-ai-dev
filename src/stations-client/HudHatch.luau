--!strict
-- The admin menu, and opening a sheet by name. (Hatching is the HatchSpin scene: decision 0153.)
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local Style = require(script.Parent:WaitForChild("Style"))
local remotes = ReplicatedStorage:WaitForChild("StationsRemotes")
local request = remotes:WaitForChild("Request") :: RemoteFunction
local player = game:GetService("Players").LocalPlayer
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local RARITY_COLOUR = App.RARITY_COLOUR
local REFUSED = App.REFUSED
local screen = App.screen
local send = App.send
local nameOf = App.nameOf
local sheets = App.sheets
local redraw = App.redraw
local show = App.show
local admin = App.admin
local adminToggle = App.adminToggle
local darker = App.darker

-- Admin menu (decisions 0038, 0049): only for players the server marks as admin (the game's owner, or
-- anyone in Studio). Its first tab lists every animal and variant: a tap adds it to your own ranch. Its
-- second spawns animals in front of you and plays their animations, its third the same for the
-- Hexbound enemies; nothing there is saved.
local adminTab = "add"
local adminTabs: { [string]: Frame } = {} -- the Spawn ("tests") and Enemies ("foes") tabs, made once
for _, key in { "tests", "foes" } do
	local tab = Instance.new("Frame")
	tab.BackgroundTransparency = 1
	tab.Size, tab.AutomaticSize = UDim2.new(1, -12, 0, 0), Enum.AutomaticSize.Y
	Style.list(tab, 10)
	tab.Visible = false
	tab.Parent = admin.body
	adminTabs[key] = tab
end
local adminAdd = { body = Instance.new("Frame"), level = 1, coat = "none" } -- the Add animals tab's rows
adminAdd.body.BackgroundTransparency = 1
adminAdd.body.Size, adminAdd.body.AutomaticSize = UDim2.new(1, -12, 0, 0), Enum.AutomaticSize.Y
Style.list(adminAdd.body, 8)
adminAdd.body.Parent = admin.body
App.adminTests = adminTabs.tests -- HudRumble adds its way in here (decision 0161)
for _, tab in adminTabs do
	-- the animations play on whatever is spawned
	local anims = Instance.new("Frame")
	anims.BackgroundTransparency = 1
	anims.Size, anims.AutomaticSize, anims.LayoutOrder = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y, 0
	Style.list(anims, 6, true, true)
	anims.Parent = tab
	local CLIPS = {
		{ "idle", "Idle" },
		{ "walk", "Walk" },
		{ "attack", "Attack" },
		{ "magic", "Power" },
		{ "hit", "Hit" },
		{ "die", "Fall" },
	}
	for i, clip in CLIPS do
		Style.button(anims, clip[2], function()
			send("look_anim", clip[1])
		end, "ghost", UDim2.fromOffset(86, 44)).LayoutOrder =
			i
	end
	Style.button(anims, "Clear", function()
		send("look_clear")
	end, "ghost", UDim2.fromOffset(86, 44)).LayoutOrder = #CLIPS
		+ 1
end
-- the Breach (decision 0148): it comes in ten seconds, to try it without waiting for the hour
Style.button(adminTabs.tests, "Bring the Breach now", function()
	if send("breach_now") then
		Style.toast(screen, "The Breach opens in ten seconds: stand in the hub", 3)
	end
end, "primary", UDim2.new(1, 0, 0, 44)).LayoutOrder =
	-1
do
	-- the server lists them in this order too (LOOKS: a species, then its variants; the foes after them all)
	local k = 0
	local function spawnButton(tab: Frame, name: string)
		k += 1
		local index = k
		Style.button(tab, `Spawn {name}`, function()
			send("look", index)
		end, "ghost", UDim2.new(1, 0, 0, 44)).LayoutOrder =
			index
	end
	for _, sp in StationConfig.SPECIES do
		spawnButton(adminTabs.tests, sp.name)
		for _, va in sp.variants do
			spawnButton(adminTabs.tests, `{va.name} ({va.tier})`)
		end
	end
	for _, f in StationConfig.FOES do
		spawnButton(adminTabs.foes, f.name)
	end
end

-- The Add animals tab (decisions 0049, 0058): one row per species and variant; a tap adds it to your own
-- ranch, every stat at level 1. The server checks the admin.
do
	local list: { { s: string, v: string? } } = {} -- in the server's order (LOOKS: a species, then its variants)
	for _, sp in StationConfig.SPECIES do
		table.insert(list, { s = sp.id })
		for _, va in sp.variants do
			table.insert(list, { s = sp.id, v = va.id })
		end
	end
	-- above the rows (SHANNON, 2026-11-27): the coat the next one comes in, and a level slider (1 to MAX_LEVEL)
	local function controls()
		local bar = Instance.new("Frame")
		bar.BackgroundTransparency, bar.LayoutOrder = 1, -1
		bar.Size = UDim2.new(1, 0, 0, 96)
		bar.Parent = adminAdd.body
		local coats = { "none" }
		for _, c in StationConfig.COATS do
			table.insert(coats, c.id)
		end
		local coatButton: TextButton
		local function coatName(): string
			local c = StationConfig.coat(adminAdd.coat)
			return if c then `Coat: {c.name}` else "Coat: none"
		end
		coatButton = Style.button(bar, coatName(), function()
			local i = table.find(coats, adminAdd.coat) or 1
			adminAdd.coat = coats[i % #coats + 1]
			coatButton.Text = coatName()
		end, "ghost", UDim2.fromOffset(220, 40))
		coatButton.TextSize = 16
		local value = Style.text(bar, "", 17, C.text, UDim2.fromOffset(200, 24))
		value.Position = UDim2.fromOffset(240, 8)
		local track = Style.frame(bar, UDim2.new(1, -20, 0, 12), C.edge)
		track.Position = UDim2.fromOffset(10, 62)
		Style.round(track, 6)
		local knob = Style.frame(track, UDim2.fromOffset(26, 26), C.gold)
		knob.AnchorPoint = Vector2.new(0.5, 0.5)
		Style.round(knob, 13)
		Style.stroke(knob, C.ink, 2)
		local max = StationConfig.MAX_LEVEL
		local function set(level: number)
			adminAdd.level = math.clamp(math.floor(level + 0.5), 1, max)
			knob.Position = UDim2.fromScale((adminAdd.level - 1) / (max - 1), 0.5)
			value.Text = `Level {StationRules.levelText(adminAdd.level)}`
		end
		set(adminAdd.level)
		local dragging = false
		local function follow(x: number)
			local f = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
			set(1 + f * (max - 1))
		end
		local hit = Instance.new("TextButton") -- a taller, unseen catch area over the thin track
		hit.BackgroundTransparency, hit.Text = 1, ""
		hit.Size, hit.Position = UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, -14)
		hit.Parent = track
		hit.MouseButton1Down:Connect(function(x: number)
			dragging = true
			follow(x)
		end)
		hit.Activated:Connect(function(input: InputObject) -- a tap sets it too
			follow(input.Position.X)
		end)
		game:GetService("UserInputService").InputChanged:Connect(function(input)
			local t = input.UserInputType
			if dragging and (t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch) then
				follow(input.Position.X)
			end
		end)
		game:GetService("UserInputService").InputEnded:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				dragging = false
			end
		end)
	end
	local function draw()
		Style.clear(adminAdd.body)
		controls()
		for k, a in list do
			local colour = RARITY_COLOUR[StationRules.rarity(a :: any)] or C.text
			local name = nameOf(a)
			local va = if a.v then StationConfig.variant(a.s, a.v) else nil
			local row = Style.button(adminAdd.body, "", function()
				local ok, code = request:InvokeServer("admin_add", k, adminAdd.level, adminAdd.coat)
				Style.toast(
					screen,
					if ok then `Added a {name} to your ranch` else REFUSED[code] or `Can't do that ({code})`,
					2
				)
			end, "ghost", UDim2.new(1, 0, 0, 64))
			row.Name, row.LayoutOrder = name, k
			Style.stroke(row, colour, 2)
			local view = Portrait.new(
				row,
				StationRules.assetOf(a.s, a.v),
				{ size = UDim2.fromOffset(52, 52), background = darker(colour) }
			)
			view.Position = UDim2.fromOffset(6, 6)
			local label =
				Style.text(row, if va then `{name} ({va.tier})` else name, 18, colour, UDim2.new(1, -220, 1, 0))
			label.Position = UDim2.fromOffset(70, 0)
			local hint = Style.text(row, "Add to my ranch", 14, C.muted, UDim2.fromOffset(140, 64)) -- at the level and coat above
			hint.AnchorPoint, hint.Position = Vector2.new(1, 0), UDim2.new(1, -12, 0, 0)
			hint.TextXAlignment = Enum.TextXAlignment.Right
		end
	end
	-- the Eggs tab (SHANNON, 2026-11-27): skip every hatching egg's time, and add eggs to the egg storage
	local eggs = Instance.new("Frame")
	eggs.BackgroundTransparency, eggs.Visible = 1, false
	eggs.Size, eggs.AutomaticSize = UDim2.new(1, -12, 0, 0), Enum.AutomaticSize.Y
	Style.list(eggs, 8)
	eggs.Parent = admin.body
	local skip = Style.button(eggs, "Skip all egg times", function()
		local ok, code = request:InvokeServer("admin_skip")
		Style.toast(screen, if ok then "Every hatching egg is ready" else REFUSED[code] or `Can't do that ({code})`, 2)
	end, "primary", UDim2.new(1, 0, 0, 48))
	skip.LayoutOrder = 0
	local all = table.clone(StationConfig.EGGS)
	for _, def in StationConfig.SECRET_EGGS do
		table.insert(all, def)
	end
	for k, def in all do
		local row = Style.card(eggs, UDim2.new(1, 0, 0, 56))
		row.LayoutOrder = k
		local name = Style.text(row, def.name, 18, C.text, UDim2.new(1, -260, 1, 0))
		name.Position = UDim2.fromOffset(14, 0)
		for n, count in { 1, 5, 10 } do
			local b = Style.button(row, `Add {count}`, function()
				local ok, code = request:InvokeServer("admin_egg", def.id, count)
				Style.toast(
					screen,
					if ok
						then `Added {count} {def.name}{if count > 1 then "s" else ""}`
						else REFUSED[code] or `Can't do that ({code})`,
					2
				)
			end, "ghost", UDim2.fromOffset(74, 40))
			b.AnchorPoint, b.Position, b.TextSize = Vector2.new(1, 0.5), UDim2.new(1, -10 - (3 - n) * 82, 0.5, 0), 15
		end
	end
	local drawn = false
	redraw.admin = function() -- the rows are drawn once, when first opened: a new profile must not scroll it back up
		Style.clear(admin.tabs)
		eggs.Visible = adminTab == "eggs"
		for _, t in { { "add", "Add animals" }, { "eggs", "Eggs" }, { "tests", "Spawn" }, { "foes", "Enemies" } } do
			Style.tab(admin, t[2], adminTab == t[1], function()
				adminTab = t[1]
				redraw.admin()
			end)
		end
		if require(ReplicatedStorage:WaitForChild("Preview")) then
			Style.tab(admin, "Animations", false, function()
				if player:GetAttribute("Admin") == true then
					show(nil)
					require(script.Parent:WaitForChild("AnimationHub")).open(function()
						show("admin")
					end)
				end
			end)
		end
		adminTabs.tests.Visible, adminTabs.foes.Visible = adminTab == "tests", adminTab == "foes"
		adminAdd.body.Visible = adminTab == "add"
		if adminTab == "add" and not drawn then
			drawn = true
			draw()
		end
	end
end
local function showAdmin()
	adminToggle.Visible = player:GetAttribute("Admin") == true
	if not adminToggle.Visible and S.openName == "admin" then
		show(nil)
	end
end
player:GetAttributeChangedSignal("Admin"):Connect(showAdmin)
showAdmin()

-- A way to open a sheet by name, for looking at the layout without walking to its prompt: set the
-- player's "UiOpen" attribute to a sheet's name ("" closes).
player:GetAttributeChangedSignal("UiOpen"):Connect(function()
	local name = player:GetAttribute("UiOpen")
	show(if type(name) == "string" and sheets[name] then name else nil)
end)

return nil
