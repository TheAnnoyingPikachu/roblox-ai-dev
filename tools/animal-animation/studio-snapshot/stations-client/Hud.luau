--!strict
-- Animal Stations HUD (decisions 0025, 0029, 0036, 0043, 0044): one scaled root frame holds a player
-- card (level, XP, coins, samples), a bottom bar with three buttons (Animals, Eggs, Waves) and a
-- set of full-screen sheets, each opened from the bar or from a prompt in the world: Animals (a card
-- with a portrait, six stat buttons and a team button for each), Eggs (storage and hatching),
-- Ranch (upgrades, at the Ranch House door), Egg vendor, Wave gate and the admin menu. The layout is
-- written in design units and scaled to the screen (UiLayout.scale), so phones and tablets get the
-- same screens as a desktop.
-- Display only: every button names an action; the server decides everything and sends the new
-- profile. Training progress between profiles is a local preview with the same pure rules.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WaveRuns = require(Shared:WaitForChild("WaveRuns"))
local LevelRules = require(Shared:WaitForChild("LevelRules"))
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationGoals = require(Shared:WaitForChild("StationGoals"))
local StationProgress = require(Shared:WaitForChild("StationProgress"))
local RumbleRules = require(Shared:WaitForChild("RumbleRules"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local StationTrade = require(Shared:WaitForChild("StationTrade"))
local UiLayout = require(Shared:WaitForChild("UiLayout"))
local Format = require(ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Format"))
local RumbleCampaign = require(Shared:WaitForChild("RumbleCampaign"))
local Ui = require(ReplicatedStorage:WaitForChild("KitRoblox"):WaitForChild("Ui"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local Style = require(script.Parent:WaitForChild("Style"))
local remotes = ReplicatedStorage:WaitForChild("StationsRemotes")
local request = remotes:WaitForChild("Request") :: RemoteFunction
local fx = remotes:WaitForChild("Fx") :: RemoteEvent

-- The HUD is this script and the Hud* modules beside it (STATION-135). What they share is on App; what
-- they share and also change is on App.S, read and written as S.name everywhere, so no part holds a
-- stale copy.
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S

-- live tuning (decision 0131): the server's values on ReplicatedStorage, applied to the shared rules here too
do
	local LiveTuning = require(Shared:WaitForChild("LiveTuning"))
	local function apply()
		local raw = {}
		for key in LiveTuning.KEYS do
			raw[key] = ReplicatedStorage:GetAttribute(`Live_{key}`)
		end
		LiveTuning.apply(raw)
	end
	apply()
	ReplicatedStorage.AttributeChanged:Connect(function(name: string)
		if string.sub(name, 1, 5) == "Live_" then
			apply()
		end
	end)
end

Ui.setTheme({ -- the Savanna look (decision 0091) for the kit's panels and labels
	font = Enum.Font.FredokaOne,
	accent = Style.C.accent,
	accentText = Style.C.ink,
	text = Style.C.ink,
	muted = Style.C.muted,
	panel = Style.C.sand,
	panelTransparency = 0,
	danger = Style.C.bad,
})

local C = Style.C
local N = Style.N
local RARITY_COLOUR = Style.RARITY
local RANK: { [string]: number } = {
	common = 1,
	uncommon = 2,
	rare = 3,
	epic = 4,
	legendary = 5,
	mythic = 6,
	divine = 7,
	celestial = 8,
	secret = 9,
	eternal = 10,
}
local ROLE_NAME: { [string]: string } = { attack = "Attack", defense = "Defence", utility = "Utility", titan = "TITAN" }
local GROUP_NAME: { [string]: string } = { pack = "Pack", solitary = "Solitary" }
local STAT_SHORT: { [string]: string } =
	{ speed = "SPD", strength = "STR", stamina = "STA", mana = "MANA", health = "HP", defence = "DEF" }
local RAINBOW = ColorSequence.new({ -- the chip of an animal in a rainbow coat (decision 0058)
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 120)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 225, 100)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 235, 140)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(120, 190, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 140, 255)),
})

local REFUSED: { [string]: string } = {
	claimed = "You've already claimed that one",
	family = "Get every animal of that family first",
	code_unknown = "That code does not work",
	code_used = "You've already used that code",
	code_limit = "You can't use any more codes",
	not_yet = "Log in on more days to claim that",
	spun = "You've had today's gift: come back tomorrow",
	tower = "Beat region 1's boss to open the tower",
	reward = "That reward does not exist",
	coins = "Not enough coins",
	trade_unknown = "That animal is not yours any more",
	trade_training = "That animal is training: stop it first",
	trade_max = "At most 4 animals in one trade",
	trade_full = "No room in a barn for that trade: upgrade the Barn",
	trade_nobody = "That player is not here",
	trade_busy = "One of you is already trading",
	trade_expired = "That trade request ran out",
	trade_none = "No trade is open",
	trade_empty = "Put an animal in the trade first",
	trade_level = `Trading opens at player level {StationTrade.MIN_LEVEL}`,
	trade_their_level = `That player can't trade yet (level {StationTrade.MIN_LEVEL})`,
	trade_limit = `You've done your {StationTrade.PER_DAY} trades today: more tomorrow`,
	trade_locked = "That animal is locked: unlock it in Animals first",
	intro_done = "You have already met the Professor",
	loan = "The Professor can't lend that one",
	loan_used = "You've had today's loan from the Professor: back tomorrow",
	loan_titan = "The War Elephant stands in for your Titan; the others for one of your team",
	loan_slot = "Pick one of your fighting animals for the legend to stand in for",
	trade_wait = "Look the trade over first: it opens in a moment",
	trade_confirming = "The trade is locked: confirm it or cancel",
	trade_off = "That player isn't taking trade requests",
	trade_closed = "Trading opens later in the beta",
	trade_ask_wait = "Give them a few seconds before asking again",
	trade_saving = "Trading needs saving on for both of you",
	trade_store = "Trading couldn't save just now: try again",
	trade_policy = "Trading isn't open to your account",
	locked = "That egg is not open yet", -- (eggs open by the best battle, never by level: QA sweep, HUD-16)
	in_team = "Take it off your team first",
	animal_locked = "Unlock it first",
	last_animal = "You can't release your last animal",
	fuse_mismatch = "Fusing takes four of the same animal and coat",
	fuse_top = "Prismatic is the top coat",
	fuse_count = "Fusing takes four of the same animal",
	full = "Your barn is full: upgrade the Barn at your ranch",
	samples = "Not enough samples",
	admin = "Admins only",
	breach_on = "The Breach is on already",
	eggs_full = "Your Egg Storage is full: upgrade it at your ranch",
	no_bait = "No bait left: one comes back every 10 minutes",
	fish_far = "Stand at the end of the jetty to fish",
	not_training = "Send an animal to train here first",
	play_none = "That run did not count",
	play_bad = "That run did not count",
	dig_open = "That square is already dug",
	dig_short = "Not enough digs left for the hammer",
	dig_over = "This dig is over",
	dig_far = "Go to your dig camp to dig",
	dig_closed = "The Fossil Dig is under construction: come back soon",
	fish_none = "That one got away",
	fish_early = "That one got away",
	fish_gone = "That one got away",
	nests_full = "Every nest is taken: upgrade the Hatchery",
	no_mill = "Build the Windmill first",
	mill_empty = "The windmill has no coins for you yet",
	visit = "That ranch isn't here any more",
	herd_empty = "Your animals haven't earned anything yet",
	not_ready = "That egg is not ready yet",
	hatching = "That egg is already hatching",
	top = "That is already at its top level",
	team_full = "Your team is full (3)",
	train_full = "Every training place is taken: upgrade the Ranch House",
	station_busy = "Another animal is training there: stop it first",
	training = "Stop its training first",
	maxed = `That stat has all {StationConfig.MAX_LEVEL - StationConfig.STAR_FROM} stars`,
	loading = "Still loading your ranch...",
	rate = "Slow down a little",
	wave = "That wave is not open yet: clear the one before it",
	no_team = "Put an animal on your team first",
	closed = "Clear the region before it first",
	in_run = "Leave your wave run first",
	tutorial = "Finish the Professor's lesson first",
	in_battle = "Not during a battle: finish or leave it first",
	busy = "The arena is busy: try again in a moment",
	skip_party = "Your party watches this fight to its end",
	field = "Every arena is busy: one is free in about %s. Or wait in the wave portal to join a party's next wave",
	arena = "The arena is not ready",
	ranch = "You have no ranch yet",
	shield = "Nothing to shield from right now",
	shield_wait = "Your shield is still recharging",
	boon = "Pick one of the three boons",
	no_fight = "No fight is on",
}

local player = game:GetService("Players").LocalPlayer
local screen = Ui.screen("StationsHud")
S.profile = nil
local tickers: { () -> () } = {} -- refresh the live text of every stat being trained
local eggTickers: { () -> () } = {} -- and of every egg hatching
-- Helpers called from one place each are fields of this table, not locals of their own (STATION-134): the
-- main chunk may hold 200 locals at once (Luau's limit), and every local a later function uses takes one
-- of them to the end. A new helper that one screen calls belongs here, or inside a `do` block.
local Hud = {}

-- Whether this player's battles are Rumble Turns (decision 0167 A): they read the campaign's words, not the waves'.
function Hud.rumbles(): boolean
	return StationConfig.RUMBLE_OPEN or player:GetAttribute("Admin") == true
end

-- The root: a frame the size of the screen in design units, scaled up or down to fit it. The
-- "UiSize" attribute of the player (a Vector2) stands in for the screen: a way to look at the
-- layout of a phone or a tablet on a desktop.
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.BorderSizePixel = 0
root.AnchorPoint, root.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
root.Parent = screen
local uiScale = Instance.new("UIScale")
uiScale.Parent = root
local function fit()
	local size = screen.AbsoluteSize
	local forced = player:GetAttribute("UiSize")
	if typeof(forced) == "Vector2" then
		size = forced
	end
	local s = UiLayout.scale(size.X, size.Y)
	uiScale.Scale = s
	root.Size = UDim2.fromOffset(size.X / s, size.Y / s)
end
screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
player:GetAttributeChangedSignal("UiSize"):Connect(fit)
fit()

local function send(action: string, ...: any): boolean
	local ok, code = request:InvokeServer(action, ...)
	if not ok and code then
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
	end
	return ok == true
end

local function nameOf(a: any): string
	local sp = StationConfig.species(a.s)
	local va = a.v and StationConfig.variant(a.s, a.v)
	return if va then va.name elseif sp then sp.name else a.s
end

-- `a` as it is right now: a training animal with the time since its last settle added (preview).
local function live(a: any): any
	if a.at == nil or a.since == nil then
		return a
	end
	return StationRules.train(a, a.at, StationProgress.trainedBetween(S.profile, a.since, Workspace:GetServerTimeNow()))
end

-- Two lines for a stat button: the stat's level ("SPD 7/70", or "SPD 70 ★5" with stars), then its battle
-- value, with the time left to the next level while training ("46  12m"), or MAX.
function Hud.statText(a: any, stat: string, training: boolean): string
	local level = StationRules.level(a, stat :: any)
	local head = `{STAT_SHORT[stat]} {StationRules.levelText(level)}`
	local value = StationRules.stat(a, stat :: any)
	if level >= StationConfig.MAX_LEVEL then
		return `{head}\n{value}  MAX`
	elseif training then
		local progress = if a.trained then a.trained[stat] - level else 0
		local left = (1 - progress)
			* StationRules.levelSeconds(level + 1)
			* 100
			/ StationProgress.value(S.profile, "grounds")
		return `{head}\n{value}   {Format.left(left)}`
	end
	return `{head}\n{value}`
end

-- The sheets and the bottom bar ---------------------------------------------------------------------

local sheets: { [string]: Style.Sheet } = {}
local redraw: { [string]: () -> () } = {}
S.openName = nil
local nav = Instance.new("Frame") -- the ranch's HUD (the dock, the goal, To battle): it makes way for the rest
function Hud.navShown() -- not under an open menu, in a fight, or before the intro is done (its tutorial shows it)
	nav.Visible = S.openName == nil and not S.fighting and (not S.intro or S.tourNav == true)
end

local function show(name: string?)
	name = if name == "shop" then "eggs" else name -- the vendor is the Eggs window's shelf
	if name and name ~= S.openName and sheets[name] then
		Style.pop(sheets[name])
	end
	-- a phone's stick and jump lie over every menu and take its taps (QA sweep, PHN-3); a battle keeps them off
	if (name == nil) ~= (S.openName == nil) then
		game:GetService("GuiService").TouchControlsEnabled = name == nil and not S.fighting
	end
	S.openName = name
	for n, sh in sheets do
		sh.backdrop.Visible = n == name
	end
	Hud.navShown()
	if name and redraw[name] and S.profile then
		redraw[name]()
	end
end

local function newSheet(name: string, heading: string, width: number?): Style.Sheet
	local sh = Style.sheet(root, name, heading, function()
		show(nil)
	end, width)
	Portrait.keepCulled(sh.body)
	sheets[name] = sh
	return sh
end

local animals = newSheet("animals", "Your animals")
local eggs = newSheet("eggs", "Eggs")
local ranch = newSheet("ranch", "Your ranch", 900) -- the two small menus of the RanchGifts board
local waves = newSheet("waves", "Wave Portal")
local admin = newSheet("admin", "Admin")
local trade = newSheet("trade", "Trade")
local gifts = newSheet("gifts", "Gifts", 820)
newSheet("goals", "Goals", 700) -- the goal log (STATION-157): HudMoments fills it
S.ranchTab = "animals" -- the group of upgrades the Ranch menu shows
for _, sh in sheets do
	Style.list(sh.body, 10, true, true)
end

-- The player, top left (decision 0114): the level in its XP ring, then the coins and the samples, each in a
-- paper pill of its own.
-- Each piece below has two layouts (decision 0114): for a desk, and for a phone (a touch screen or a short
-- one), where the bottom corners are Roblox's (the walking stick, jump). `layouts` holds each piece's.
local layouts: { (small: boolean) -> () } = {}
local top = Instance.new("Frame")
top.Name = "Player"
top.BackgroundTransparency = 1
top.Position, top.Size = UDim2.fromOffset(14, 12), UDim2.fromOffset(440, 60)
Style.list(top, 8, true).VerticalAlignment = Enum.VerticalAlignment.Center
top.Parent = root
local levelPill = Style.pill(top, UDim2.fromOffset(204, 60), 30)
local xpRing, setXp = Style.pie(levelPill, 50, C.info, C.cardHi)
xpRing.Position = UDim2.fromOffset(5, 5)
local badge = Style.frame(xpRing, UDim2.fromOffset(38, 38), C.accent)
badge.AnchorPoint, badge.Position, badge.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 2
Style.round(badge, 19)
Style.stroke(badge, C.ink, 3)
local badgeText = Style.text(badge, "1", 19, C.accentText, UDim2.fromScale(1, 1))
badgeText.TextXAlignment, badgeText.ZIndex = Enum.TextXAlignment.Center, 3
local levelText = Style.text(levelPill, "Level 1", 18, C.text, UDim2.new(1, -78, 0, 20))
levelText.Position = UDim2.fromOffset(64, 10)
local xpText = Style.small(levelPill, "", 13, C.muted, UDim2.new(1, -78, 0, 16))
xpText.Position = UDim2.fromOffset(64, 32)
local function purse(kind: string, width: number): TextLabel
	local pill = Style.pill(top, UDim2.fromOffset(width, 40), 20)
	local row, text = Style.amount(pill, kind, "0")
	row.Position = UDim2.fromOffset(10, 7)
	return text
end
local coinsText = purse("coins", 112)
local samplesText = purse("samples", 92)
table.insert(layouts, function(small) -- a phone: the level is only its ring
	levelPill.Size = UDim2.fromOffset(if small then 60 else 204, 60)
	levelText.Visible, xpText.Visible = not small, not small
end)

-- Everything that makes way for an open menu and for a fight: the dock, the goal, To battle, what is waiting.
nav.Name = "Nav"
nav.BackgroundTransparency = 1
nav.Size = UDim2.fromScale(1, 1)
nav.Parent = root

-- The dock (decision 0114): what is done most is always up on the left edge, each button a picture, a word
-- and its key. No menu to open first.
local dock = Instance.new("Frame")
dock.Name = "Dock"
dock.BackgroundTransparency = 1
dock.Position, dock.Size = UDim2.fromOffset(16, 96), UDim2.fromOffset(84, 480)
local dockList = Style.list(dock, 12)
dock.Parent = nav
local hotkeys: { [Enum.KeyCode]: { sheet: string?, run: () -> () } } = {}
local function dockButton(
	label: string,
	icon: string,
	key: Enum.KeyCode,
	onClick: () -> (),
	sheet: string?
): (TextLabel, TextButton)
	local b = Style.button(dock, label, onClick, "ghost", UDim2.fromOffset(84, 68))
	b.LayoutOrder, b.TextSize, b.TextYAlignment = #dock:GetChildren() - 1, 15, Enum.TextYAlignment.Bottom
	local inset = (b:FindFirstChild("Label") :: TextLabel):FindFirstChild("Inset") :: UIPadding
	inset.PaddingBottom = UDim.new(0, 5)
	local art = Style.icon(b, icon, 38)
	art.AnchorPoint, art.Position, art.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 4), 2
	local cap = Style.key(b, tostring(b.LayoutOrder))
	cap.AnchorPoint, cap.Position = Vector2.new(0.5, 0.5), UDim2.fromOffset(4, 4)
	hotkeys[key] = { sheet = sheet, run = onClick }
	local dot = Style.dot(b, "")
	dot.Visible = false
	table.insert(layouts, function(small)
		b.Size, b.TextSize =
			UDim2.fromOffset(if small then 72 else 84, if small then 58 else 68), if small then 13 else 15
		art.Size = UDim2.fromOffset(if small then 30 else 38, if small then 30 else 38)
	end)
	return dot, b
end

S.hideResult = function() end -- set once the fight panel exists

-- Travel: a pop-out beside its button with the hub, your ranch and the wave arena (no teleport pads)
local travel = Style.panel(nav, UDim2.fromOffset(236, 214))
travel.AnchorPoint, travel.Position, travel.Visible = Vector2.new(0, 1), UDim2.fromOffset(114, 488), false
travel.ZIndex = 5 -- over the notes, which stand beside it on a phone
local places = Instance.new("Frame")
places.BackgroundTransparency = 1
places.Position, places.Size = UDim2.fromOffset(12, 10), UDim2.new(1, -24, 1, -20)
Style.list(places, 10)
places.Parent = travel
Style.text(places, "Go to…", 20, C.text, UDim2.new(1, 0, 0, 26))
local ranchPlace = Style.button(places, "Ranch menu", function() -- a phone's More button holds it
	travel.Visible = false
	show("ranch")
end, "primary", UDim2.new(1, 0, 0, 44))
ranchPlace.LayoutOrder = 1
function Hud.travelTo(action: string, ...: any)
	travel.Visible = false
	local ok, code = request:InvokeServer(action, ...)
	if not ok then
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
	else
		show(nil)
		S.hideResult()
	end
end
for k, p in
	{
		{ "The hub", "info", "travel", "hub" },
		{ "My ranch", "good", "home" },
		{ "Wave arena", "danger", "travel", "arena" },
	}
do
	local b = Style.button(places, p[1], function()
		Hud.travelTo(table.unpack(p, 3)) -- not p[4]: a nil there is an extra argument, and "home" takes none
	end, p[2], UDim2.new(1, 0, 0, 44))
	b.LayoutOrder = k + 1
	if p[4] == "arena" then
		Hud.arenaPlace = b -- refresh names it, once the server has said who is an admin
	end
end

-- Sound (decision 0122): music and effects volume and mute, from a button on the Go to… panel (a phone's More
-- opens it too). The volumes are saved; the profile sets them on the sound groups (Style.volumes).
do
	local steps = StationProgress.SOUND_STEPS
	local panel = Style.panel(nav, UDim2.fromOffset(232, 318))
	panel.AnchorPoint, panel.Position, panel.Visible = travel.AnchorPoint, travel.Position, false
	local list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.Position, list.Size = UDim2.fromOffset(12, 10), UDim2.new(1, -24, 1, -20)
	Style.list(list, 10)
	list.Parent = panel
	Style.text(list, "Sound & visuals", 20, C.text, UDim2.new(1, 0, 0, 26))
	local function current(): StationProgress.Sound
		local p = S.profile
		return if p and p.sound then p.sound else { music = steps, effects = steps, mute = false }
	end
	local labels: { [string]: TextLabel } = {}
	local muteButton: TextButton
	local function drawSound()
		local now = current()
		labels.music.Text = `Music  {now.music * 10}%`
		labels.effects.Text = `Effects  {now.effects * 10}%`
		muteButton.Text = if now.mute then "Sound off: turn on" else "Mute all"
	end
	local function setSound(music: number, effects: number, mute: boolean)
		local p = S.profile
		if p then -- straight away, before the save answers
			p.sound = { music = music, effects = effects, mute = mute }
			Style.volumes(music, effects, mute, steps)
			drawSound()
		end
		request:InvokeServer("sound", music, effects, mute)
	end
	for k, which in { "music", "effects" } do
		local row = Instance.new("Frame")
		row.BackgroundTransparency, row.LayoutOrder = 1, k
		row.Size = UDim2.new(1, 0, 0, 40)
		row.Parent = list
		labels[which] = Style.text(row, "", 17, C.text, UDim2.new(1, -96, 1, 0))
		for n, step in { -1, 1 } do
			local b = Style.button(row, if step < 0 then "−" else "+", function()
				local now = current()
				local m, e = now.music, now.effects
				if which == "music" then
					m = math.clamp(m + step, 0, steps)
				else
					e = math.clamp(e + step, 0, steps)
				end
				setSound(m, e, false)
			end, "ghost", UDim2.fromOffset(44, 40))
			b.Position, b.TextSize = UDim2.new(1, -96 + (n - 1) * 52, 0, 0), 22
		end
	end
	muteButton = Style.button(list, "", function()
		local now = current()
		setSound(now.music, now.effects, not now.mute)
	end, "primary", UDim2.new(1, 0, 0, 44))
	muteButton.LayoutOrder = 3
	-- every player's way back into the intro (QA sweep, RUM-7; HudIntro, which loads later, has Hud.replayIntro)
	local replay = Style.button(list, "Replay the intro", function()
		panel.Visible = false
		if Hud.replayIntro then
			Hud.replayIntro()
		end
	end, "ghost", UDim2.new(1, 0, 0, 44))
	replay.LayoutOrder = 5
 local animalFX = require(script.Parent:WaitForChild("AnimalPresence"))
 local qualityButton = Style.button(list, "Animal FX  •  " .. animalFX.label(), function()
  animalFX.cycle()
 end, "ghost", UDim2.new(1, 0, 0, 40))
 qualityButton.LayoutOrder = 4
 game:GetService("Players").LocalPlayer:GetAttributeChangedSignal("AnimalFXQuality"):Connect(function()
  qualityButton.Text = "Animal FX  •  " .. animalFX.label()
 end)
	local open = Style.button(travel, "Sound", function()
		travel.Visible = false
		drawSound()
		panel.Visible = true
	end, "ghost", UDim2.fromOffset(72, 28))
	open.AnchorPoint, open.Position, open.TextSize, open.ZIndex = Vector2.new(1, 0), UDim2.new(1, -12, 0, 10), 14, 3
	nav:GetPropertyChangedSignal("Visible"):Connect(function()
		panel.Visible = false
	end)
	travel:GetPropertyChangedSignal("Visible"):Connect(function()
		if travel.Visible then
			panel.Visible = false
		end
	end)
	table.insert(layouts, function(small) -- where Go to… stands (its own layout runs after this one)
		panel.AnchorPoint = if small then Vector2.new(1, 1) else Vector2.new(0, 1)
		panel.Position = if small then UDim2.new(1, -182, 1, -112) else UDim2.fromOffset(114, 488)
	end)
	S.applySound = function()
		local now = current()
		Style.volumes(now.music, now.effects, now.mute, steps)
	end
end

-- Visit a ranch (decision 0128): a Visit button on the Go to… panel lists the other players' ranches here. A
-- teleporter's prompt opens the same list as the Teleport menu (decision 0151), with the hub and the player's own
-- ranch first. It scrolls past seven rows, so it fits a phone with a full server.
do
	local panel = Style.panel(nav, UDim2.fromOffset(232, 200))
	panel.Visible = false
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency, list.BorderSizePixel = 1, 0
	list.ScrollBarThickness, list.ScrollBarImageColor3 = 6, C.muted
	list.AutomaticCanvasSize, list.CanvasSize = Enum.AutomaticSize.Y, UDim2.new()
	list.Position, list.Size = UDim2.fromOffset(12, 10), UDim2.new(1, -24, 1, -20)
	Style.list(list, 10)
	list.Parent = panel
	local function fill(all: boolean)
		Style.clear(list)
		Style.text(list, if all then "Teleport to…" else "Visit…", 20, C.text, UDim2.new(1, -10, 0, 26))
		local n, others = 0, 0
		local function row(text: string, kind: string, action: string, ...: any)
			local args = table.pack(...)
			n += 1
			local b = Style.button(list, text, function()
				panel.Visible = false
				Hud.travelTo(action, table.unpack(args, 1, args.n))
			end, kind, UDim2.new(1, -10, 0, 44))
			b.LayoutOrder, b.TextSize = n, 16
		end
		if all then
			row("The hub", "info", "travel", "hub")
			row("My ranch", "good", "home")
		end
		for _, other in game:GetService("Players"):GetPlayers() do
			if other ~= player and other:GetAttribute("Ranch") then
				others += 1
				row(`{other.DisplayName}'s ranch`, "good", "visit", other.UserId)
			end
		end
		if others == 0 then
			local none =
				Style.small(list, "No one else is here yet. Invite a friend!", 14, C.muted, UDim2.new(1, -10, 0, 40))
			n += 1
			none.LayoutOrder = n
		end
		-- the player's own six training grounds (QA sweep, PLAY-38: each a 30 to 40 second walk from the gate)
		for k, st in StationConfig.STATIONS do
			row(st.name, "ghost", "home", k)
		end
		panel.Size = UDim2.fromOffset(232, 56 + math.min(n, 7) * 54)
	end
	function Hud.teleportMenu()
		travel.Visible = false
		fill(true)
		panel.Visible = true
	end
	local open = Style.button(travel, "Visit", function()
		travel.Visible = false
		fill(false)
		panel.Visible = true
	end, "ghost", UDim2.fromOffset(60, 28))
	open.AnchorPoint, open.Position, open.TextSize, open.ZIndex = Vector2.new(1, 0), UDim2.new(1, -90, 0, 10), 14, 3
	nav:GetPropertyChangedSignal("Visible"):Connect(function()
		panel.Visible = false
	end)
	travel:GetPropertyChangedSignal("Visible"):Connect(function()
		if travel.Visible then
			panel.Visible = false
		end
	end)
	table.insert(layouts, function(small) -- where Go to… stands
		panel.AnchorPoint = if small then Vector2.new(1, 1) else Vector2.new(0, 1)
		panel.Position = if small then UDim2.new(1, -182, 1, -112) else UDim2.fromOffset(114, 488)
	end)
end

dockButton("Animals", "paw", Enum.KeyCode.One, function()
	show("animals")
end, "animals")
local eggsDot = dockButton("Eggs", "egg", Enum.KeyCode.Two, function()
	show("eggs")
end, "eggs")
local _, ranchButton = dockButton("Ranch", "home", Enum.KeyCode.Three, function()
	show("ranch")
end, "ranch")
local giftsDot, giftsButton = dockButton("Gifts", "gift", Enum.KeyCode.Four, function()
	request:InvokeServer("rewards") -- count today first
	show("gifts")
end, "gifts")
giftsButton.BackgroundColor3 = Color3.fromRGB(255, 233, 168)
local _, travelButton = dockButton("Travel", "travel", Enum.KeyCode.Five, function()
	travel.Visible = not travel.Visible
end)
travelButton.BackgroundColor3 = Color3.fromRGB(207, 232, 251)
local tradeDot, tradeButton = dockButton("Trade", "swap", Enum.KeyCode.Six, function()
	show("trade")
end, "trade")
if not StationTrade.ON then -- off until trading is hardened (SHANNON, 2026-11-24)
	tradeButton.Visible, hotkeys[Enum.KeyCode.Six] = false, nil
end
local _, moreButton = dockButton("More", "cog", Enum.KeyCode.Seven, function()
	travel.Visible = not travel.Visible
end)
hotkeys[Enum.KeyCode.Seven] = nil
nav:GetPropertyChangedSignal("Visible"):Connect(function()
	if not nav.Visible then -- not when a menu closes: key 5 closes one and opens this list (QA sweep, PLAY-27)
		travel.Visible = false
	end
end)
-- A desk: one column on the left edge. A phone: Animals, Eggs, Gifts and More in a square above jump,
-- where the right thumb rests; Ranch and Travel fold into More.
table.insert(layouts, function(small)
	ranchButton.Visible, travelButton.Visible, moreButton.Visible = not small, not small, small
	tradeButton.Visible = StationTrade.ON and not small
	ranchPlace.Visible = small
	dockList.FillDirection = if small then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	dockList.Wraps = small
	dock.AnchorPoint = if small then Vector2.new(1, 1) else Vector2.zero
	-- Roblox's jump button is bigger and higher on a touch screen over 500 pixels across (a tablet): stand over it
	local lift = if Style.touch() and math.min(screen.AbsoluteSize.X, screen.AbsoluteSize.Y) > 500 then -220 else -112
	dock.Position = if small then UDim2.new(1, -14, 1, lift) else UDim2.fromOffset(16, 96)
	dock.Size = if small then UDim2.fromOffset(156, 128) else UDim2.fromOffset(84, 480)
	travel.Size = UDim2.fromOffset(236, if small then 268 else 214) -- room for Visit and Sound by the title
	travel.AnchorPoint = if small then Vector2.new(1, 1) else Vector2.new(0, 1)
	travel.Position = if small then UDim2.new(1, -182, 1, lift) else UDim2.fromOffset(114, 488)
end)

-- To battle (key B): the biggest button on the screen says which wave is next.
do
	local battle = Style.button(nav, "", function()
		S.openWaves()
	end, "good", UDim2.fromOffset(296, 72))
	battle.Name = "ToBattle"
	battle.AnchorPoint, battle.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -20)
	Style.radius(battle, 20)
	local crest = Instance.new("ImageLabel") -- the shield with a paw (STATION-150)
	crest.BackgroundTransparency, crest.Image = 1, Style.ICONS.shield
	crest.Position, crest.Size, crest.ZIndex = UDim2.fromOffset(14, 12), UDim2.fromOffset(48, 48), 2
	crest.Parent = battle
	local battleTitle = Style.text(battle, "To battle", 28, Color3.fromRGB(35, 52, 15), UDim2.fromOffset(170, 30))
	battleTitle.Position, battleTitle.ZIndex = UDim2.fromOffset(72, 9), 2
	local battleSub = Style.small(battle, "", 13, Color3.fromRGB(35, 52, 15), UDim2.fromOffset(180, 16))
	battleSub.Position, battleSub.ZIndex = UDim2.fromOffset(72, 43), 2
	table.insert(layouts, function(small)
		battle.Size = UDim2.fromOffset(if small then 250 else 296, if small then 58 else 72)
		battle.Position = UDim2.new(0.5, 0, 1, if small then -12 else -20)
		crest.Size, crest.Position =
			UDim2.fromOffset(if small then 38 else 48, if small then 38 else 48),
			UDim2.fromOffset(12, if small then 10 else 12)
		battleTitle.TextSize, battleTitle.Position =
			if small then 22 else 28, UDim2.fromOffset(if small then 60 else 72, if small then 5 else 9)
		battleSub.Position = UDim2.fromOffset(if small then 60 else 72, if small then 33 else 43)
	end)
	local battleKey = Style.key(battle, "B")
	battleKey.AnchorPoint, battleKey.Position = Vector2.new(1, 0.5), UDim2.new(1, -16, 0.5, 0)
	hotkeys[Enum.KeyCode.B] = {
		sheet = "waves",
		run = function()
			S.openWaves()
		end,
	}
	function Hud.nextWave(text: string)
		battleSub.Text = text
	end

	-- the next reward (decision 0175): how far to the boss's chest, on a bar over To battle, once the tutorial is done
	local ahead, setAhead = Style.bar(nav, UDim2.fromOffset(296, 24), C.accent)
	ahead.Name, ahead.Visible = "NextReward", false
	ahead.AnchorPoint = Vector2.new(0.5, 1)
	local aheadText = Style.small(ahead, "", 13, C.text, UDim2.fromScale(1, 1))
	aheadText.TextXAlignment, aheadText.ZIndex = Enum.TextXAlignment.Center, 2
	table.insert(layouts, function(small)
		ahead.Size = UDim2.fromOffset(if small then 250 else 296, if small then 20 else 24)
		ahead.Position = UDim2.new(0.5, 0, 1, if small then -76 else -98)
	end)
	local StationIntro = require(Shared:WaitForChild("StationIntro"))
	function Hud.nextReward(p: StationProgress.Profile?)
		ahead.Visible = p ~= nil and StationIntro.step(p) == nil
		if p == nil or not ahead.Visible then
			return
		end
		local now = math.floor(game:GetService("Workspace"):GetServerTimeNow())
		local wins, cards = RumbleCampaign.ahead(p, #StationProgress.fighters(p), now)
		aheadText.Text = `{Format.plural(wins, "win")} to the boss: {Format.plural(cards, "new card")}`
		setAhead(1 - wins / RumbleRules.LEVELS)
	end
end

-- A key from the dock opens its menu, closes it again, or goes straight from one menu to another. B too: on the
-- open portal window it only closes it (QA sweep, HUD-9: it started a wave fight from any tab).
UserInputService.InputBegan:Connect(function(input, typing)
	local hot = hotkeys[input.KeyCode]
	if typing or hot == nil or S.fighting or (S.intro and not S.tourNav) then
		return
	elseif hot.sheet and S.openName == hot.sheet then
		Style.sound("close")
		show(nil)
	else
		Style.sound("tab")
		if hot.sheet == nil and S.openName then
			show(nil) -- Travel has no sheet: the open menu makes way first (QA sweep, PLAY-27)
		end
		hot.run()
	end
end)

-- The goal (decision 0115): the next thing to do and what it pays, always at the top.
do
	local goal = Style.pill(nav, UDim2.fromOffset(456, 58), 16)
	goal.Name = "Goal"
	App.goalStrip = goal -- (HudTour hides it but on its own card)
	local openLog = Instance.new("TextButton") -- the strip opens the goal log
	openLog.Name, openLog.Text, openLog.BackgroundTransparency = "Open", "", 1
	openLog.Size, openLog.ZIndex = UDim2.fromScale(1, 1), 5
	openLog:SetAttribute("Guide", "GoalStrip") -- (the tutorial rings it: HudTour)
	openLog.Parent = goal
	openLog.Activated:Connect(function()
		show("goals")
	end)
	goal.AnchorPoint, goal.Position, goal.Visible = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 12), false
	Style.icon(goal, "goal", 34).Position = UDim2.fromOffset(12, 12)
	local goalText = Style.text(goal, "", 17, C.text, UDim2.new(1, -212, 0, 20))
	goalText.Position, goalText.TextWrapped, goalText.TextTruncate =
		UDim2.fromOffset(54, 8), false, Enum.TextTruncate.AtEnd
	local goalBar, setGoal = Style.bar(goal, UDim2.fromOffset(140, 10), C.good)
	goalBar.Position = UDim2.fromOffset(54, 35)
	local goalCount = Style.small(goal, "", 12, C.muted, UDim2.fromOffset(104, 14))
	goalCount.Position = UDim2.fromOffset(202, 33)
	local goalPays = Style.frame(goal, UDim2.fromOffset(144, 42), C.cardHi)
	goalPays.AnchorPoint, goalPays.Position = Vector2.new(1, 0.5), UDim2.new(1, -8, 0.5, 0)
	Style.round(goalPays, 12)
	local goalPaysIcon = Instance.new("ImageLabel")
	goalPaysIcon.BackgroundTransparency = 1
	goalPaysIcon.Position, goalPaysIcon.Size = UDim2.fromOffset(5, 5), UDim2.fromOffset(32, 32)
	goalPaysIcon.Parent = goalPays
	local goalPaysText = Style.text(goalPays, "", 14, C.text, UDim2.new(1, -46, 1, 0))
	table.insert(layouts, function(small) -- a phone: narrower, the reward as its picture only
		goal.Size = UDim2.fromOffset(if small then 350 else 456, 58)
		goalPays.Size = UDim2.fromOffset(if small then 42 else 144, 42)
		goalText.Size = UDim2.new(1, if small then -110 else -212, 0, 20)
		goalPaysText.Visible = not small
	end)
	goalPaysText.Position = UDim2.fromOffset(42, 0)
	-- `text` nil hides the strip (every goal is done).
	function Hud.showGoal(text: string?, f: number?, count: string?, pays: string?, icon: string?)
		goal.Visible = text ~= nil
		goalText.Text, goalCount.Text = text or "", count or ""
		goalPaysText.Text, goalPaysIcon.Image = pays or "", icon or ""
		setGoal(f or 0)
	end
end

-- What is hatching and what is training, beside the dock: two small pills side by side (SHANNON, 2026-12-03:
-- "make the egg hatching ui a bit smaller ... and put a similar training UI next to it"), the soonest three of each.
do
	local WIDE, ROW = 200, 30
	local waiting = Instance.new("Frame")
	waiting.Name, waiting.BackgroundTransparency, waiting.Visible = "Waiting", 1, false
	waiting.Size = UDim2.fromOffset(2 * WIDE + 8, 3 * ROW + 12)
	waiting.Parent = nav
	local waitList = Style.list(waiting, 8, true)
	type Row = { row: Frame, art: ImageLabel, name: TextLabel, left: TextLabel, fill: Frame }
	local function tray(name: string, order: number): (Frame, { Row })
		local pill = Style.pill(waiting, UDim2.fromOffset(WIDE, 40), 14)
		pill.Name, pill.LayoutOrder = name, order
		local rows: { Row } = {}
		for k = 1, 3 do
			local row = Instance.new("Frame")
			row.BackgroundTransparency = 1
			row.Position, row.Size = UDim2.fromOffset(8, 6 + (k - 1) * ROW), UDim2.new(1, -16, 0, ROW - 2)
			row.Parent = pill
			local art = Style.icon(row, "egg", 24)
			art.Position = UDim2.fromOffset(0, 2)
			local label = Style.text(row, "", 13, C.text, UDim2.new(1, -30, 0, 15))
			label.Position, label.TextWrapped, label.TextTruncate =
				UDim2.fromOffset(30, 0), false, Enum.TextTruncate.AtEnd
			local bar = Style.frame(row, UDim2.new(1, -86, 0, 6), C.cardHi)
			bar.Position = UDim2.fromOffset(30, 19)
			Style.round(bar, 3)
			local fill = Style.frame(bar, UDim2.fromScale(0, 1), C.accent)
			Style.round(fill, 3)
			local left = Style.small(row, "", 12, C.text, UDim2.fromOffset(52, 14))
			left.AnchorPoint, left.Position, left.TextXAlignment =
				Vector2.new(1, 0), UDim2.new(1, 0, 0, 13), Enum.TextXAlignment.Right
			rows[k] = { row = row, art = art, name = label, left = left, fill = fill }
		end
		return pill, rows
	end
	local hatching, eggRows = tray("Hatching", 1)
	local training, trainRows = tray("Training", 2)
	type Item = { icon: string, name: string, left: number, f: number, colour: Color3, up: boolean? }
	-- each training animal's stat and level as last seen, and until when its row says "+1" (QA sweep, PLAY-38)
	local trained: { [number]: { stat: string, level: number, pop: number } } = {}
	-- fills a pill with the soonest of `items`; `most` rows at most; hidden when there are none
	local function fill(pill: Frame, rows: { Row }, items: { Item }, most: number)
		table.sort(items, function(x, y)
			return x.left < y.left
		end)
		for k, w in rows do
			local r = if k <= most then items[k] else nil
			w.row.Visible = r ~= nil
			if r then
				w.art.Image = Style.image(r.icon)
				w.name.Text = r.name
				w.left.Text = if r.up then "+1" elseif r.left <= 0 then "Ready!" else Format.left(r.left)
				w.fill.Size, w.fill.BackgroundColor3 = UDim2.fromScale(math.clamp(r.f, 0, 1), 1), r.colour
			end
		end
		pill.Visible = #items > 0
		pill.Size = UDim2.fromOffset(pill.Size.X.Offset, 10 + math.min(#items, most) * ROW)
	end
	-- Called once a second and whenever the save changes.
	function Hud.waiting()
		local p, now = S.profile, Workspace:GetServerTimeNow()
		local hatches: { Item }, trains: { Item } = {}, {}
		for _, e in p.eggs do
			local def = e.since and StationConfig.egg(e.egg)
			if def then
				local due = StationProgress.dueAt(p, e) :: number
				table.insert(hatches, {
					icon = "egg",
					name = def.name,
					left = math.max(0, due - now),
					f = (now - e.since) / math.max(1, due - e.since),
					colour = C.accent,
				})
			end
		end
		for _, a in p.animals do
			local station = a.at and a.since and StationConfig.station(a.at)
			local cur = if station then live(a) else a
			local level = if station then StationRules.level(cur, station.stat) else StationConfig.MAX_LEVEL
			local seen = trained[a.id]
			if station == nil then
				trained[a.id] = nil
			elseif seen == nil or seen.stat ~= station.stat then
				trained[a.id] = { stat = station.stat, level = level, pop = 0 }
			elseif level > seen.level then -- a point has landed: a second and a half of "+1", and a chime
				seen.level, seen.pop = level, os.clock() + 1.5
				if not S.fighting and not S.intro then
					Style.sound("train_done")
				end
			end
			if station and level < StationConfig.MAX_LEVEL then
				local f = if cur.trained then cur.trained[station.stat] - level else 0
				table.insert(trains, {
					icon = "paw",
					name = `{nameOf(a)} · {STAT_SHORT[station.stat]} {level + 1}`,
					left = (1 - f) * StationRules.levelSeconds(level + 1) * 100 / StationProgress.value(p, "grounds"),
					f = f,
					colour = C.info,
					up = trained[a.id].pop > os.clock(),
				})
			end
		end
		local small = Style.compact(root.Size.Y.Offset) -- a phone: the soonest of each only, under the purses
		local most = if small then 1 else 3
		fill(hatching, eggRows, hatches, most)
		fill(training, trainRows, trains, most)
		waiting.Visible = #hatches + #trains > 0
		waitList.VerticalAlignment = if small then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Bottom
		waiting.AnchorPoint = if small then Vector2.zero else Vector2.new(0, 1)
		waiting.Position = if small then UDim2.fromOffset(14, 80) else UDim2.new(0, 114, 1, -22)
	end
end

-- Top right: who else is here, with a way to bring a friend; under it a note when an egg is ready to open.
do
	local side = Instance.new("Frame")
	side.Name = "Side"
	side.BackgroundTransparency = 1
	side.AnchorPoint, side.Position, side.Size = Vector2.new(1, 0), UDim2.new(1, -14, 0, 12), UDim2.fromOffset(300, 140)
	local sideList = Style.list(side, 12)
	sideList.HorizontalAlignment = Enum.HorizontalAlignment.Right
	side.Parent = nav
	local mates = Style.pill(side, UDim2.fromOffset(120, 44), 22)
	mates.Name = "Mates"
	local faces = Instance.new("Frame")
	faces.BackgroundTransparency = 1
	faces.Position, faces.Size = UDim2.fromOffset(8, 6), UDim2.new(1, -16, 0, 32)
	local faceList = Style.list(faces, 6, true)
	faceList.VerticalAlignment, faceList.HorizontalAlignment =
		Enum.VerticalAlignment.Center, Enum.HorizontalAlignment.Right
	faces.Parent = mates
	local matesText = Style.small(faces, "Play together", 13, C.text, UDim2.fromOffset(92, 16))
	matesText.LayoutOrder = 0
	function Hud.invite() -- Roblox's invite prompt (the Waves window's open places use it too)
		local SocialService = game:GetService("SocialService")
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and can then
			pcall(SocialService.PromptGameInvite, SocialService, player)
		else
			Style.toast(screen, "Invites are not open here: share the game's link instead")
		end
	end
	local invite = Style.button(faces, "+ Invite", Hud.invite, "good", UDim2.fromOffset(88, 30))
	invite.TextSize, invite.LayoutOrder = 15, 99
	local function showMates()
		for _, f in faces:GetChildren() do
			if f:IsA("ImageLabel") then
				f:Destroy()
			end
		end
		local small = Style.compact(root.Size.Y.Offset)
		local others = 0
		for _, other in game:GetService("Players"):GetPlayers() do
			if other ~= player and not small then -- a phone has no room for faces: the row would grow with the server
				others += 1
				local face = Instance.new("ImageLabel")
				face.Size, face.BackgroundColor3, face.LayoutOrder = UDim2.fromOffset(32, 32), C.info, others
				face.Image = `rbxthumb://type=AvatarHeadShot&id={other.UserId}&w=48&h=48`
				Style.round(face, 16)
				Style.stroke(face, C.ink, 2)
				face.Parent = faces
			end
		end
		-- a Roblox friend here: battles pay a tenth more (decision 0175)
		matesText.Text = if player:GetAttribute("Friend") then "✓ Friend +10%" else "Friends: +10%"
		matesText.Visible = not small
		-- a phone has no room for that line: the button says it
		invite.Text = if not small
			then "+ Invite"
			elseif player:GetAttribute("Friend") then "✓ +10%"
			else "Invite +10%"
		invite.TextSize = if small then 13 else 15
		mates.Size = UDim2.fromOffset((if small then 104 else 202) + others * 38, 44)
	end
	game:GetService("Players").PlayerAdded:Connect(showMates)
	player:GetAttributeChangedSignal("Friend"):Connect(showMates)
	game:GetService("Players").PlayerRemoving:Connect(function()
		task.defer(showMates)
	end)
	showMates()
	local eggNote = Style.pill(side, UDim2.fromOffset(300, 62), 16)
	eggNote.Name, eggNote.Visible, eggNote.LayoutOrder = "EggReady", false, 2
	Style.icon(eggNote, "egg", 44).Position = UDim2.fromOffset(9, 9)
	local eggNoteText = Style.text(eggNote, "", 16, C.text, UDim2.new(1, -140, 0, 20))
	eggNoteText.Position, eggNoteText.TextWrapped, eggNoteText.TextTruncate =
		UDim2.fromOffset(60, 11), false, Enum.TextTruncate.AtEnd
	Style.small(eggNote, "At your hatchery", 13, C.muted, UDim2.new(1, -140, 0, 16)).Position = UDim2.fromOffset(60, 33)
	local eggNoteAt = 0
	local eggGo = Style.button(eggNote, "Go", function()
		Hud.wayTo(eggNoteAt)
	end, "primary", UDim2.fromOffset(64, 40))
	eggGo.AnchorPoint, eggGo.Position = Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, -2)
	-- The note for hatching egg `k` (nil: none is ready).
	function Hud.eggReady(k: number?, name: string?)
		eggNote.Visible, eggNoteAt = k ~= nil, k or 0
		eggNoteText.Text = `{name or "Egg"} ready!`
	end
	table.insert(layouts, function(small)
		showMates()
		eggNote.Size = UDim2.fromOffset(if small then 250 else 300, 62)
		-- a phone's dock fills the right edge under the letter: the notes stand left of it, under the goal, and the
		-- invite row last of them, clear of the Breach's STRIKE button
		side.Position = if small then UDim2.new(1, -180, 0, 80) else UDim2.new(1, -14, 0, 12)
		mates.LayoutOrder = if small then 3 else 0
	end)
	-- messages always stack under the notes and move down when a note shows (STATION-160): Style.toast's stack
	game:GetService("RunService").Heartbeat:Connect(function()
		local notes = 0
		for _, note in side:GetChildren() do
			notes += if note ~= mates and note:IsA("GuiObject") and note.Visible then 1 else 0
		end
		-- a phone has room for two of these above the battle button: the invite row steps aside for two notes
		mates.Visible = notes < 2 or not Style.compact(root.Size.Y.Offset)
		local stack = screen:FindFirstChild("Messages") :: Frame?
		if stack == nil then
			return
		end
		-- a phone: along the top, in the middle, clear of the dock and To battle (QA sweep, HUD-4: over the dock)
		local small = Style.compact(root.Size.Y.Offset)
		local list = stack:FindFirstChildOfClass("UIListLayout") :: UIListLayout
		list.HorizontalAlignment = if small then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Right
		stack.AnchorPoint = Vector2.new(if small then 0.5 else 1, 0)
		if small then
			stack.Position = UDim2.new(0.5, 0, 0, 4)
			return
		end
		local bottom = 150
		if nav.Visible and side.Visible then
			for _, note in side:GetChildren() do
				if note:IsA("GuiObject") and note.Visible then
					bottom =
						math.max(bottom, note.AbsolutePosition.Y + note.AbsoluteSize.Y - screen.AbsolutePosition.Y + 10)
				end
			end
		end
		stack.Position = UDim2.new(1, -16, 0, bottom)
	end)
end

-- Admin button, bottom right: only for players the server marks as admin (decision 0038)
local adminToggle = Style.button(root, "Admin", function()
	show(if S.openName == "admin" then nil else "admin")
end, "ghost", UDim2.fromOffset(84, 40))
adminToggle.AnchorPoint, adminToggle.Position = Vector2.new(1, 1), UDim2.new(1, -16, 1, -22)
adminToggle.TextSize = 16
adminToggle.ZIndex = 0 -- under the travel panel and the notices, which a phone lays over it
table.insert(layouts, function(small) -- a phone: clear of jump, under the notes
	adminToggle.AnchorPoint = if small then Vector2.new(1, 0) else Vector2.new(1, 1)
	adminToggle.Position = if small then UDim2.new(1, -182, 0, 12) else UDim2.new(1, -16, 1, -22)
end)
function Hud.relayout()
	local small = Style.compact(root.Size.Y.Offset)
	for _, lay in layouts do
		lay(small)
	end
	if S.profile then
		Hud.waiting()
	end
end
root:GetPropertyChangedSignal("Size"):Connect(Hud.relayout)
Style.onInput(Hud.relayout)
Hud.relayout()

-- What the parts below need from this script. They are loaded in the order they were written: each
-- takes what it needs from App as locals of its own and adds what it makes.
App.C = C
App.RARITY_COLOUR = RARITY_COLOUR
App.RANK = RANK
App.ROLE_NAME = ROLE_NAME
App.GROUP_NAME = GROUP_NAME
App.STAT_SHORT = STAT_SHORT
App.RAINBOW = RAINBOW
App.REFUSED = REFUSED
App.screen = screen
App.tickers = tickers
App.eggTickers = eggTickers
App.Hud = Hud
App.root = root
App.uiScale = uiScale
App.send = send
App.nameOf = nameOf
App.live = live
App.sheets = sheets
App.redraw = redraw
App.nav = nav
App.show = show
App.animals = animals
App.eggs = eggs
App.ranch = ranch
App.waves = waves
App.admin = admin
App.trade = trade
App.gifts = gifts
App.coinsText = coinsText
App.tradeDot = tradeDot
App.adminToggle = adminToggle

for _, part in
	{
		"HudAnimals",
		"HudRanch",
		"HudEggs",
		"HudGifts",
		"HudTrade",
		"HudWaves",
		"HudFight",
		"HudWaveMenu",
		"HudHover",
		"HudHatch",
		"HudIntro",
		"HudGuide",
		"HudTour",
		"HudMoments",
		"HudBreach",
		"HudNotices",
		"HudFishing",
		"HudGames",
		"HudDig",
		"HudPrompts",
		"HudRumble",
	}
do
	require(script.Parent:WaitForChild(part))
end

local rewardWords = App.rewardWords
local iconsOf = App.iconsOf
local giftsReady = App.giftsReady
local result = App.result
local resultTitle = App.resultTitle
local resultSub = App.resultSub
local drops = App.drops
local boonRow = App.boonRow
local showRarity = App.showRarity
local began = App.began
local again = App.again
local leave = App.leave
local showStars = App.showStars
local coinBurst = App.coinBurst
local offerBoons = App.offerBoons
local buttons = App.buttons

-- Refreshing ------------------------------------------------------------------------------------------

local function refresh()
	if S.profile == nil then
		return
	end
	local level = StationProgress.playerLevel(S.profile)
	local from, to = StationProgress.xpFor(level), StationProgress.xpFor(level + 1)
	badgeText.Text = tostring(level)
	levelText.Text = `Level {level}`
	xpText.Text = `{Format.short(S.profile.xp - from)} / {Format.short(to - from)} XP`
	setXp((S.profile.xp - from) / math.max(1, to - from))
	coinsText.Text = Format.short(S.profile.coins)
	samplesText.Text = Format.short(S.profile.samples)
	local best = S.profile.best
	if Hud.rumbles() then
		local region, fromLevel = RumbleCampaign.here(
			S.profile,
			#StationProgress.fighters(S.profile),
			math.floor(game:GetService("Workspace"):GetServerTimeNow())
		)
		Hud.nextWave(`Region {region} · Level {fromLevel}`)
	else
		Hud.nextWave(
			if best == 0
				then "Wave 1 · your first fight"
				else `Wave {math.min(best + 1, LevelRules.LAST)} · your best is {best}`
		)
	end
	Hud.arenaPlace.Text = if Hud.rumbles() then "Battle arena" else "Wave arena"
	Hud.nextReward(if Hud.rumbles() then S.profile else nil)
	local goal = StationGoals.next(S.profile)
	if goal then
		local done, of = StationGoals.progress(S.profile, goal)
		local items = StationGoals.items(S.profile, goal)
		Hud.showGoal(goal.text, done / of, StationGoals.label(S.profile, goal), rewardWords(items), (iconsOf(items)))
	else
		Hud.showGoal(nil)
	end
	Hud.waiting()
	if S.openName and redraw[S.openName] then
		redraw[S.openName]()
	end
end

-- Eggs open one at a time: a second press waits until the first one's hatch and reveal are over, so
-- three ready eggs never hatch on top of each other. The nest is kept, not the prompt: the eggs are
-- drawn again after each opening and their places in the list move up.
do
	local queue: { Vector3 } = {}
	local working = false
	S.hatchFree = 0 -- os.clock() when the last hatch's moment is over
	function Hud.openEgg(nest: Vector3)
		for _, n in queue do
			if (n - nest).Magnitude < 1 then
				return
			end
		end
		table.insert(queue, nest)
		if working then
			return
		end
		working = true
		while queue[1] do
			while os.clock() < S.hatchFree do
				task.wait(0.1)
			end
			local at = table.remove(queue, 1) :: Vector3
			for _, p in CollectionService:GetTagged("Egg") do
				local shell = p.Parent
				if
					p:GetAttribute("Ranch") == player:GetAttribute("Ranch")
					and shell
					and shell:IsA("BasePart")
					and (shell.Position - at).Magnitude < 1
				then
					S.hatchFree = os.clock() + 2 -- until "hatched" says how long this one shows
					if not send("open", p:GetAttribute("Index")) then
						S.hatchFree = 0
					end
					break
				end
			end
		end
		working = false
	end
end

-- The prompts in the world: the Ranch House door, the egg storage and a finished egg (the owner
-- only), the wave gate and the vendors' stalls.
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, who)
	-- (nothing in a battle or the intro: E is a battle key too, and a menu opened over the battle; QA sweep, HUD-27.
	-- The tutorial lets the eggs', the storage's and the house's prompts through: HudTour)
	local ours = S.tourNav
		and (
			CollectionService:HasTag(prompt, "Egg")
			or CollectionService:HasTag(prompt, "EggStorage")
			or CollectionService:HasTag(prompt, "RanchMenu")
		)
	if who ~= player or S.fighting or (S.intro and not ours) then
		return
	end
	local mine = prompt:GetAttribute("Ranch") == who:GetAttribute("Ranch")
	local owners = CollectionService:HasTag(prompt, "RanchMenu")
		or CollectionService:HasTag(prompt, "EggStorage")
		or CollectionService:HasTag(prompt, "Egg")
		or CollectionService:HasTag(prompt, "Mill")
		or CollectionService:HasTag(prompt, "Fishing")
		or CollectionService:HasTag(prompt, "TrainGame")
		or CollectionService:HasTag(prompt, "FossilDig")
	if owners and not mine then
		Style.toast(screen, "This is not your ranch")
	elseif CollectionService:HasTag(prompt, "RanchMenu") then
		show("ranch")
	elseif CollectionService:HasTag(prompt, "EggStorage") then
		show("eggs")
	elseif CollectionService:HasTag(prompt, "HubTrade") then -- the hub's Trading Post
		show("trade")
	elseif CollectionService:HasTag(prompt, "HubGifts") then -- the hub's Gift Stand
		request:InvokeServer("rewards")
		show("gifts")
	elseif CollectionService:HasTag(prompt, "HubSpin") then -- the hub's Gift Wheel
		Hud.spinHub()
	elseif CollectionService:HasTag(prompt, "WaveGate") then
		S.openWaves()
	elseif CollectionService:HasTag(prompt, "Teleporter") then -- the hub's and every ranch's (decision 0151)
		Hud.teleportMenu()
	elseif CollectionService:HasTag(prompt, "Egg") then
		Hud.openEgg((prompt.Parent :: BasePart).Position)
	elseif CollectionService:HasTag(prompt, "Mill") then
		send("collect")
	elseif CollectionService:HasTag(prompt, "Fishing") then -- the Fishing Hole's jetty (decision 0159)
		Hud.fish(prompt.Parent :: BasePart)
	elseif CollectionService:HasTag(prompt, "TrainGame") then -- a training ground's game (decision 0180)
		Hud.train(prompt:GetAttribute("Station"))
	elseif CollectionService:HasTag(prompt, "FossilDig") then
		Hud.dig()
	elseif CollectionService:HasTag(prompt, "Vendor") and prompt:GetAttribute("Kind") == "eggs" then
		show("shop") -- no gear vendor until gear exists (decision 0121)
	end
end)

task.spawn(function() -- once a second: countdowns, and a finished egg can be opened
	while true do
		task.wait(1)
		if S.profile then -- the Eggs button's dot: eggs ready to open at the hatchery
			local ready, now = 0, Workspace:GetServerTimeNow()
			local first: number?, firstName: string? = nil, nil
			for k, e in S.profile.eggs do
				local def = e.since and StationConfig.egg(e.egg)
				if def and now >= (StationProgress.dueAt(S.profile, e) :: number) then
					ready += 1
					first, firstName = first or k, firstName or def.name
				end
			end
			eggsDot.Text, eggsDot.Visible = tostring(ready), ready > 0
			Hud.eggReady(first, firstName)
			Hud.waiting()
			local week, month, spin = giftsReady()
			giftsDot.Text, giftsDot.Visible = "!", week or month or spin
		end
		if S.openName == "animals" then
			for _, tick in tickers do
				tick()
			end
		elseif S.openName == "eggs" then
			for _, tick in eggTickers do
				tick()
			end
		end
		for _, prompt in CollectionService:GetTagged("Egg") do
			local due = prompt:GetAttribute("Due")
			local ready = type(due) == "number" and Workspace:GetServerTimeNow() >= due;
			(prompt :: ProximityPrompt).ActionText = if ready then "Open" else "Hatching"
			local sparkle = prompt.Parent and prompt.Parent:FindFirstChildOfClass("ParticleEmitter")
			if sparkle then
				sparkle.Enabled = ready
			end
		end
		for _, prompt in CollectionService:GetTagged("Mill") do -- what the owner's windmill holds, on its till
			if S.profile and prompt:GetAttribute("Ranch") == player:GetAttribute("Ranch") then
				local held = StationProgress.held(S.profile, Workspace:GetServerTimeNow())
				local full = held >= StationProgress.millRate(S.profile) * StationProgress.MILL_HOURS
				local text =
					`{Format.commas(held)} {if held == 1 then "coin" else "coins"}{if full then " (full)" else ""}`
				(prompt :: ProximityPrompt).ObjectText = text
				for _, d in (prompt.Parent :: Instance):GetDescendants() do
					if d:IsA("TextLabel") then
						d.Text = text
					end
				end
			end
		end
	end
end)

fx.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind == "profile" then
		local first = S.profile == nil
		local before = if first then 0 else StationProgress.playerLevel(S.profile)
		local bestBefore = if first then math.huge else S.profile.best
		S.profile = payload
		S.applySound()
		local level = StationProgress.playerLevel(payload)
		if not first and level > before then
			task.spawn(Hud.levelUp, level) -- it waits out a fight
		end
		for _, d in StationConfig.EGGS do -- a new best wave that opens an egg (decision 0132)
			if d.wave and bestBefore < d.wave and payload.best >= d.wave then
				task.spawn(Hud.levelUp, d)
			end
		end
		if first then
			task.spawn(request.InvokeServer, request, "rewards") -- today counts for the planners
			if payload.intro and (payload.tour or 0) == 0 then -- a returning player: what happened while away (0121)
				task.delay(2, Hud.welcomeBack, payload, workspace:GetServerTimeNow())
			end
		end
		refresh()
		Hud.intro()
	elseif kind == "intro" then -- the Professor's battle `k` is won (decisions 0116 and 0158)
		Hud.introWon()
	elseif kind == "announce" then -- another player's rare hatch (SHANNON, 2026-11-24)
		Hud.announce(payload.who, payload.what)
	elseif kind == "hatched" then -- the case spin and the stat reels (decision 0153); nothing hatches in the world
		S.hatchFree = math.huge -- the next egg waits until this scene is closed
		task.spawn(function()
			local ok, err = pcall(
				require(script.Parent:WaitForChild("HatchSpin")).play,
				screen,
				payload,
				function(row: Frame, close: () -> ())
					task.spawn(send, "seen") -- the reels have landed: the pen may show it
					Hud.hatchChoice(payload, row, close)
				end
			)
			if not ok then
				warn(`[Hud] hatch scene: {err}`)
			end
			S.hatchFree = 0
		end)
	elseif kind == "wavedone" then
		local took = string.format("%.1f", payload.seconds)
		S.readyAt = os.clock() + (payload.readyIn or 0)
		local skip = root:FindFirstChild("SkipWave")
		if skip then
			(skip :: GuiObject).Visible = false
		end
		Style.clear(drops)
		Style.clear(boonRow)
		drops.Visible = payload.won
		S.music(if payload.won then "win" else "lose")
		showStars(payload.stars or 0)
		S.party = payload.party or 1
		local goals = "★ win   ★ nobody knocked out   ★ you fire every power attack"
		if payload.won then
			resultTitle.Text, resultTitle.TextColor3 =
				if payload.last
					then `Wave {payload.wave} cleared: the Legion is beaten!`
					else `Wave {payload.wave} cleared!`,
				N.gold
			local pot = if payload.pot then payload.pot.coins else 0
			resultSub.Text = `{took} seconds{if payload.first then "  ·  First clear!" else ""}{if payload.mvp
				then `  ·  Best hitter: {payload.mvp} ({Format.short(payload.mvpDmg or 0)})`
				else ""}\n{goals}`
			Hud.runLine(
				if payload.streak == nil
					then ""
					elseif pot > 0 then `{payload.streak} in a row: the pot is now {Format.commas(pot)}`
					else `{payload.streak} in a row: keep winning to fill the pot`
			)
			S.run = if payload.streak
				then {
					streak = payload.streak,
					pot = pot,
					boons = payload.boons or {},
					best = (S.run ~= nil and S.run.best) or payload.first == true, -- a wave never cleared before
					at = os.clock(),
				}
				else nil
			Style.amount(drops, "coins", `+{Format.commas(payload.coins)}`, N.text)
			Style.amount(drops, "xp", `+{payload.xp} XP`, N.text)
			if payload.samples > 0 then
				Style.amount(drops, "samples", `+{payload.samples}`, N.text)
			end
			coinBurst()
			if payload.chest then
				Style.toast(screen, `Boss chest! {rewardWords(payload.chest)}`, 5, "good", (iconsOf(payload.chest)))
			end
			S.wave = math.min(payload.wave + 1, LevelRules.LAST)
			again.Text = if payload.last then `Fight wave {S.wave} again` else `Fight wave {S.wave}`
			if payload.offer then -- pick a boon: it starts the next wave
				offerBoons(payload.offer, S.wave, payload.boons, payload.twice)
				if (payload.party or 1) > 1 then -- a party votes, 7 seconds (the server's VOTE_SECONDS): the ring
					local panel = boonRow.Parent :: GuiObject
					local heading = panel:FindFirstChild("Title") :: TextLabel?
					if heading then
						heading.Text = "Vote for a boon"
					end
					App.voteClock(7)
					task.delay(7, function()
						if panel.Visible then -- time is up: the server picks and the next wave starts
							panel.Visible, result.Visible = false, false
						end
					end)
				end
			end
			buttons(payload.offer == nil)
			local golden = table.find(payload.boons or {}, "golden") ~= nil -- Golden Hour doubles a bank
			leave.Text = if pot > 0
				then `Leave and bank +{Format.commas(if golden then pot * 2 else pot)}{if golden then " (x2)" else ""}`
				else "Leave the arena"
		else
			resultTitle.Text, resultTitle.TextColor3 = `Wave {payload.wave}: beaten`, N.bad
			resultSub.Text = `Your team lost in {took} seconds to {payload.foes}`
			Hud.runLine("")
			-- how the run ended, and the weakest stat of the team as the one thing to do about it
			local low: { name: string, stat: string, level: number }? = nil
			for _, id in if S.profile then S.profile.team else {} do
				local _, a = StationProgress.find(S.profile, id)
				for _, stat in if a then StationConfig.STATS else {} do
					local level = StationRules.level(a :: any, stat)
					if low == nil or level < low.level then
						low = { name = nameOf(a), stat = STAT_SHORT[stat], level = level }
					end
				end
			end
			local kept = if S.run then math.floor(S.run.pot * WaveRuns.LOSS_KEEP / 100) else 0
			-- how close it was (decision 0123): the Legion's health left
			local left = math.clamp(math.ceil((payload.foeLeft or 1) * 100), 1, 100)
			local close = if left <= 15
				then `So close: the Legion had only {left}% of its health left.`
				else `The Legion still had {left}% of its health.`
			Hud.runOver(
				`Stopped at wave {payload.wave}`,
				{
					{ tostring(payload.wins or 0), "waves won this run" },
					{ Format.commas(kept), "banked: half the pot" },
					{ `x{#(payload.boons or {})}`, "boons picked this run" },
				},
				if low
					then `{close} Your {low.name}'s {low.stat} is only level {low.level}: training it is the quickest gain.`
					else "Hatch three animals and put them in your team.",
				S.run ~= nil and S.run.best
			)
			S.run = nil
			S.wave = payload.wave
			again.Text = `Try wave {S.wave} again`
			buttons(true)
			leave.Text = "Leave the arena"
		end
		result.Visible = true
	elseif kind == "began" then -- a shared fight's wave, started by another player or by the vote (decision 0108)
		began(payload.wave)
	elseif kind == "votes" then
		local votes = (boonRow.Parent :: Instance):FindFirstChild("Votes") :: TextLabel?
		if votes then
			votes.Text = `{payload.voted} of {payload.of} have voted`
		end
		App.showVotes(payload.picks or {}) -- each voter's avatar on the card they picked (STATION-160)
	elseif kind == "boon" then
		local voted = boonRow.Parent :: GuiObject
		voted.Visible, result.Visible = false, false
		local picked = WaveRuns.boon(payload.id)
		if S.run then -- the run's stack, top left in the fight
			table.insert(S.run.boons, payload.id)
			S.run.at = os.clock()
		end
		if picked and (S.party or 1) > 1 then
			Style.toast(screen, `The party's boon: {picked.name}`, 3, "good")
		end
		if payload.again then -- Twin Picks: the rest of the offer, for the second pick
			result.Visible = true
			App.offerBoons(payload.again, S.wave, S.run and S.run.boons or {}, false)
			local heading = voted:FindFirstChild("Title") :: TextLabel?
			if heading then
				heading.Text = "Twin Picks: pick your second boon"
			end
			if (S.party or 1) > 1 then
				App.voteClock(7)
			end
		end
	elseif kind == "over" then
		S.run = nil
		S.hideResult()
		S.music(nil)
		Style.toast(screen, "Another party took the field: your run is banked", 5)
	elseif kind == "banked" then
		S.run = nil
		if payload.lost and payload.coins > 0 then
			Style.toast(
				screen,
				`Run over after {payload.waves} waves: you keep half the pot, +{Format.commas(payload.coins)} coins`,
				5
			)
		elseif payload.coins > 0 or payload.samples > 0 then
			Style.toast(
				screen,
				`Run banked: +{Format.plural(payload.coins, "coin")}{if payload.samples > 0
					then ` and {Format.plural(payload.samples, "sample")}`
					else ""}`,
				5,
				"good"
			)
		end
		local egg = payload.egg and StationConfig.egg(payload.egg)
		if egg then -- Jackpot Egg (decision 0120)
			Style.toast(screen, `Prize Egg: {Format.a(egg.name)} for your Egg Storage!`, 6, "good")
		end
	elseif kind == "waveshow" then
		local took = string.format("%.0f", payload.seconds)
		Style.toast(screen, `Wave {payload.wave}: {if payload.won then "won" else "lost"} in {took}s`, 7)
	elseif kind == "trade_invite" then
		S.invite = { from = payload.from, name = payload.name, at = os.clock() }
		Style.toast(screen, `{payload.name} wants to trade: open Trade`, 5)
		tradeDot.Text, tradeDot.Visible = "!", true
		if S.openName == "trade" then
			redraw.trade()
		end
	elseif kind == "trade" then
		if payload.closed then
			S.tradeState = nil
			S.tradePeek = nil
			local said = ({
				declined = "They said no to the trade",
				cancelled = "The trade was cancelled",
				left = "The other player left: the trade is off",
				failed = "The trade could not finish",
			})[payload.closed]
			if said then
				Style.toast(screen, said, 4)
			end
		else
			local opening = S.tradeState == nil
			payload.at = os.clock()
			S.tradeState = payload
			if opening and S.openName ~= "trade" then
				show("trade")
				return
			end
		end
		if S.openName == "trade" then
			redraw.trade()
		end
	elseif kind == "trade_done" then
		Style.sound("claim")
		Style.toast(
			screen,
			`Trade done with {payload.with}: you got {if #payload.got > 0
				then table.concat(payload.got, ", ")
				else "nothing"}`,
			5,
			"good"
		)
	elseif kind == "goal" then -- a goal reached and paid (decision 0115)
		Style.sound("claim")
		Style.toast(
			screen,
			`Goal done: {payload.text}. You got {rewardWords(payload.items)}`,
			5,
			"good",
			(iconsOf(payload.items))
		)
	elseif kind == "granted" then -- an exclusive animal: bought for Robux or the beta reward (decision 0117)
		Style.sound("claim")
		showRarity(payload.animal)
		Style.toast(
			screen,
			if payload.why == "beta"
				then "You claimed every gift this month: a beta thank-you!"
				else "Thank you for your purchase!",
			6,
			"good"
		)
	elseif kind == "full_purchase" then
		Style.toast(screen, "Your Barn is full: release an animal and your purchase arrives", 8, "bad")
	elseif kind == "reward" then
		Style.sound("claim")
		Style.toast(screen, `You got: {rewardWords(payload.items)}`, 4, "good", (iconsOf(payload.items)))
	elseif kind == "spun" then
		Hud.landWheel(payload)
	elseif kind == "fish" then -- a cast's bite, or what was landed (decision 0159)
		Hud.fishFx(payload)
	elseif kind == "play" then -- a training game's course, or how a run went (decision 0180)
		Hud.playFx(payload)
	elseif kind == "dig" then
		Hud.digFx(payload)
	elseif kind == "collected" then
		Style.toast(
			screen,
			`Collected {Format.plural(payload, "coin")} from your ranch`, -- the Windmill's or the animals' (PLAY-39)
			4
		)
	elseif kind == "bought" then
		Style.sound("buy") -- the Eggs window says what was bought, once a purchase (QA sweep, PLAY-28)
	elseif kind == "upgraded" then
		Style.sound("buy")
		local u = StationConfig.upgrade(payload)
		if u and S.profile then
			local v = StationProgress.value(S.profile, u.id)
			v = if u.id == "drums" then RumbleRules.headStart(v) else v -- (QA sweep, ECO-11)
			local gap = if string.sub(u.gives, 1, 1) == "%" then "" else " " -- "115% training speed" (HUD-25)
			Style.toast(screen, `{u.name} upgraded: {v}{gap}{u.gives}`, 4)
		end
	elseif kind == "refused" then
		Style.toast(screen, REFUSED[payload] or `Can't do that ({payload})`, nil, "bad")
	end
end)

-- Ask for the profile until the server has loaded it.
task.spawn(function()
	for _ = 1, 30 do
		if request:InvokeServer("profile") then
			return
		end
		task.wait(1)
	end
end)
